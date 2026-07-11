class Api::V1::Accounts::Openclaw::DevopsController < Api::V1::Accounts::Openclaw::BaseController
  def show
    render json: Integrations::Openclaw::DevopsService.new.status
  end

  def approve_command
    render json: Integrations::Openclaw::DevopsService.new.approve_command(command_params[:command])
  end

  private

  def command_params
    params.permit(:command)
  end
end
