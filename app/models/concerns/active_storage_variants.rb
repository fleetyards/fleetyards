# frozen_string_literal: true

module ActiveStorageVariants
  extend ActiveSupport::Concern

  # A vector has no representations to make -- it draws at whatever size it is
  # handed -- so these are the content types that fall outside the sizes below.
  # "image/svg" is not a registered type, but it is what a hand-rolled client
  # sends, and Marcel passes a declared type through when the bytes tell it no
  # better.
  VECTOR_CONTENT_TYPES = ["image/svg+xml", "image/svg"].freeze

  REPRESENTATION_SIZES = {
    small: {format: :webp, resize_to_limit: [500, 500], saver: {quality: 80}},
    medium_small: {format: :webp, resize_to_limit: [750, 750], saver: {quality: 82}},
    medium: {format: :webp, resize_to_limit: [1000, 1000], saver: {quality: 82}},
    large: {format: :webp, resize_to_limit: [2000, 2000], saver: {quality: 82}},
    xlarge: {format: :webp, resize_to_limit: [3000, 3000], saver: {quality: 82}}
  }.freeze

  # Each inline crop is a download, a decode and an upload, run one after the
  # other before the response. One is what a single picture costs; a folder of
  # fleetchart views made it twenty-four and ran the request into the proxy's
  # timeout, so a save carrying more than this leaves all of them to the job.
  INLINE_TRIM_LIMIT = 1

  # How long a queued crop counts as on its way. TrimAttachmentJob's five
  # retries back off for about ten minutes in all, but the preprocessing queue
  # runs one job at a time per worker, and a whole ship's views with their
  # representations can keep a crop waiting about as long again before its
  # first attempt. A crop still listed after this was lost rather than slow --
  # and nothing else would ever take it off.
  PENDING_TRIM_TTL = 30.minutes

  included do
    class_attribute :trimmed_attachment_names, default: [], instance_writer: false

    # Captured in `after_save` and read in `after_commit`: Rails clears
    # `attachment_changes` between the two, so asking there answers an empty
    # list and the callback below never fires at all.
    after_save :remember_new_attachments
    after_commit :preprocess_representations, if: :has_new_attachments?
  end

  class_methods do
    # Opts an attachment into being cropped to its opaque bounds on the way in,
    # before any representation of it exists. See AttachmentTrimmer for what
    # counts as empty and why nothing without an alpha channel is touched.
    def trim_attachment(*names)
      self.trimmed_attachment_names = trimmed_attachment_names + names.map(&:to_s)
    end
  end

  # Only what this save attached: the trim re-attaches what it crops, and a
  # record with twenty views would otherwise queue every one of them again for
  # every single crop.
  def preprocess_representations
    trim_inline = uploaded_attachment_names.count { |name| trim_pending?(name) } <= INLINE_TRIM_LIMIT

    new_attachment_names.each do |name|
      attachment = send(name)
      next unless attachment.attached? && attachment.representable?

      # Representations of the padded original would only be thrown away by the
      # crop that follows, which re-attaches and brings this callback round
      # again on the blob worth building them from.
      if !trim_pending?(name)
        PreprocessRepresentationsJob.perform_async(attachment.blob.id)
      elsif trim_inline && uploaded_attachment_names.include?(name)
        trim_now(name)
      else
        enqueue_trim(name)
      end
    end
  end

  # Called by TrimAttachmentJob once it is done with the attachment, whether it
  # cropped it, found nothing to crop or gave up on it.
  def settle_trim(name)
    return unless tracks_pending_trims?

    self.class.where(id:).update_all(["pending_trims = pending_trims - ?::text", name])
    reload_pending_trims
    pending_trim_settled
  end

  # Drops the crops that outlived PENDING_TRIM_TTL. The cutoff is applied in
  # SQL, so a view queued again since this record was read stays listed.
  def settle_stale_trims
    return unless tracks_pending_trims?

    cutoff = PENDING_TRIM_TTL.ago
    return if pending_trims.values.none? { |queued_at| Time.zone.parse(queued_at) < cutoff }

    self.class.where(id:).update_all([<<~SQL.squish, cutoff.iso8601(6)])
      pending_trims = COALESCE(
        (SELECT jsonb_object_agg(key, value) FROM jsonb_each_text(pending_trims)
          WHERE value::timestamptz >= ?::timestamptz),
        '{}'::jsonb
      )
    SQL
    reload_pending_trims
    pending_trim_settled
  end

  # What is still on its way, oldest first. An entry past PENDING_TRIM_TTL is
  # left out even before the sweep removes it.
  def live_pending_trims
    return [] unless tracks_pending_trims?

    cutoff = PENDING_TRIM_TTL.ago

    pending_trims
      .map { |name, queued_at| [name, Time.zone.parse(queued_at)] }
      .select { |_name, queued_at| queued_at >= cutoff }
      .sort_by { |name, queued_at| [queued_at, name] }
      .map(&:first)
  end

  def new_attachment_names
    @new_attachment_names || []
  end

  private

  # The crop replaces the blob, so the response is built from the padded
  # original whenever it runs behind the request -- the emblem is drawn with
  # its transparent canvas around it until something reloads the page. Doing it
  # here costs a download and a crop, and only where the bytes are already in
  # storage, which is what the trim is for.
  def trim_now(name)
    attachment = send(name)

    return if AttachmentTrimmer.new(attachment).call

    PreprocessRepresentationsJob.perform_async(attachment.blob.id)
  rescue => error
    # Deliberately broad. This runs after the record is committed, so nothing
    # here can undo the save -- an unreadable file, a storage hiccup, a decoder
    # gap -- and raising would turn a picture that could not be cropped into a
    # failed request for a record that is already written. The job is the path
    # that retries, so the work is handed back to it.
    Rails.logger.warn("Inline trim of #{self.class.name}##{id} #{name} failed: #{error.class}")
    enqueue_trim(name)
  end

  # The crop behind the request replaces the blob the response named, so the
  # record keeps a list of what is still on its way for a client to wait on.
  def enqueue_trim(name)
    if tracks_pending_trims?
      queued_at = Time.current.iso8601(6)

      self.class.where(id:)
        .update_all(["pending_trims = pending_trims || jsonb_build_object(?::text, ?::text)", name, queued_at])
      write_pending_trims(pending_trims.merge(name => queued_at))
    end

    TrimAttachmentJob.perform_async(self.class.name, id, name)
  end

  def pending_trim_settled
  end

  def tracks_pending_trims?
    has_attribute?(:pending_trims)
  end

  # Written past the dirty tracking: the column was already set in SQL, and a
  # later save must not write back a list a job has since shortened.
  def write_pending_trims(entries)
    self.pending_trims = entries
    clear_attribute_changes([:pending_trims])
  end

  def reload_pending_trims
    write_pending_trims(self.class.where(id:).pick(:pending_trims) || {})
  end

  def remember_new_attachments
    @new_attachment_names = one_attachment_names.select { |name| attachment_changes.key?(name) }
    @uploaded_attachment_names = @new_attachment_names.select { |name| already_uploaded?(name) }
  end

  def uploaded_attachment_names
    @uploaded_attachment_names || []
  end

  # A signed id or a blob names a file the direct-upload endpoint has already
  # put in storage, so it can be read straight away. Anything else -- a file
  # posted with the form -- ActiveStorage uploads in an `after_commit` of its
  # own, which may not have run yet: that one has to go through the job, whose
  # retry is what waits for the bytes.
  def already_uploaded?(name)
    change = attachment_changes[name]

    # A purge is a change too, and `DeleteOne` names no attachable. Asked here
    # rather than left to the caller because this runs for every attachment the
    # save touched, before anything has decided which of them are still there.
    return false unless change.respond_to?(:attachable)

    change.attachable.is_a?(String) || change.attachable.is_a?(ActiveStorage::Blob)
  end

  def trim_pending?(name)
    return false unless trimmed_attachment_names.include?(name)

    attachment = send(name)
    attachment.attached? && attachment.blob.metadata[:trimmed].blank?
  end

  def one_attachment_names
    self.class.reflect_on_all_attachments
      .select { |attachment| attachment.macro == :has_one_attached }
      .map { |attachment| attachment.name.to_s }
  end

  def has_new_attachments?
    new_attachment_names.any?
  end
end
