# config/initializers/active_storage.rb

ActiveSupport.on_load(:active_storage_blob) do
  def self.ransackable_attributes(auth_object = nil)
    ["filename", "created_at", "service_name", "metadata"]
  end
end

ActiveSupport.on_load(:active_storage_attachment) do
  def self.ransackable_attributes(auth_object = nil)
    ["blob_id", "created_at", "id", "name", "record_id", "record_type"]
  end
end

# A USDZ is a zip archive, so Marcel names it application/zip from its bytes.
# AR Quick Look only takes the file under its own type, and the public bucket
# serves each file under the type it was stamped with at upload.
Marcel::MimeType.extend "model/vnd.usdz+zip", extensions: %w[usdz], parents: "application/zip"

# Marcel has no glTF type, so a holo the sc_data imports upload went up as
# application/octet-stream, which the CDN serves uncompressed. Under its own
# type it is compressed.
Marcel::MimeType.extend "model/gltf-binary", extensions: %w[glb], magic: [[0, "glTF"]]
Marcel::MimeType.extend "model/gltf+json", extensions: %w[gltf], parents: "application/json"

# The mirror store answers in bursts of 5xx and timeouts, each already retried
# by the SDK. A copy can wait: back off over a few hours, and report once if it
# never goes through rather than on every attempt -- these jobs are not
# ApplicationJobs, so a re-raise would also get Sidekiq's 25 retries.
#
# A purge is left alone: Blob#purge destroys the row before deleting the file,
# so a retry finds no blob and is discarded, and the orphan would go unseen.
Rails.application.config.after_initialize do
  require "aws-sdk-s3"

  transient = [
    Seahorse::Client::NetworkingError,
    Aws::S3::Errors::Http500Error,
    Aws::S3::Errors::Http502Error,
    Aws::S3::Errors::Http503Error,
    Aws::S3::Errors::Http504Error,
    Aws::S3::Errors::InternalError,
    Aws::S3::Errors::BadGateway,
    Aws::S3::Errors::ServiceUnavailable,
    Aws::S3::Errors::SlowDown,
    Aws::S3::Errors::GatewayTimeout,
    Aws::S3::Errors::RequestTimeout
  ]

  ActiveStorage::MirrorJob.retry_on(*transient, attempts: 10, wait: :polynomially_longer) do |_job, error|
    Appsignal.report_error(error)
  end
end
