# frozen_string_literal: true

module ApplicationCable
  class Channel < ActionCable::Channel::Base
    class_attribute :accepted_oauth_scope, instance_writer: false

    # Most channels stream for `current_user` and check nothing else, so a
    # token connection would otherwise receive the whole account's live
    # updates whatever its scopes. A token connection is therefore refused
    # everywhere except on a channel that names the scope it accepts, and a
    # channel added later stays closed to tokens until it opts in.
    def self.accepts_oauth_scope(scope)
      self.accepted_oauth_scope = scope
    end

    before_subscribe :reject_token_without_scope

    # `try`: channel tests stub only the identifiers they name.
    private def oauth_token
      connection.try(:oauth_token)
    end

    private def reject_token_without_scope
      token = oauth_token
      return if token.nil?
      return if accepted_oauth_scope.present? && token.includes_scope?(accepted_oauth_scope)

      reject
      throw :abort
    end
  end
end
