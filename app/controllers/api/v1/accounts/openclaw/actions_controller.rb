class Api::V1::Accounts::Openclaw::ActionsController < Api::V1::Accounts::Openclaw::BaseController
  def create
    result = Integrations::Openclaw::ActionService.new(account: Current.account, params: action_params).perform

    render json: result
  end

  private

  def action_params
    params.permit(:conversation_id, :agent_bot_id, actions: [:type, :content, :auto_reply, { labels: [] }])
  end
end
