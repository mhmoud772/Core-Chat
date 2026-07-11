class Api::V1::Accounts::Openclaw::BaseController < ApplicationController
  before_action :current_account
  before_action :verify_openclaw_signature

  private

  def current_account
    @current_account ||= Account.find(params[:account_id])
    Current.account = @current_account
  end

  def verify_openclaw_signature
    secret = ENV.fetch('OPENCLAW_WEBHOOK_SECRET', nil)
    return render_unauthorized('OPENCLAW_WEBHOOK_SECRET is not configured') if secret.blank?

    expected_signature = OpenSSL::HMAC.hexdigest('SHA256', secret, request.raw_post)
    provided_signature = request.headers['X-Openclaw-Signature'].to_s.delete_prefix('sha256=')

    if provided_signature.bytesize == expected_signature.bytesize &&
       ActiveSupport::SecurityUtils.secure_compare(provided_signature, expected_signature)
      return
    end

    render_unauthorized('Invalid OpenClaw signature')
  end
end
