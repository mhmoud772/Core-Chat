class Integrations::Openclaw::ActionService
  PRIVATE_NOTE_ACTIONS = {
    'suggest_reply' => 'OpenClaw suggested reply',
    'summarize' => 'OpenClaw summary'
  }.freeze

  def initialize(account:, params:)
    @account = account
    @params = params
  end

  def perform
    applied_actions = actions.filter_map { |action| apply_action(action.to_h.with_indifferent_access) }

    { applied_actions: applied_actions }
  end

  private

  attr_reader :account, :params

  def actions
    params[:actions] || []
  end

  def apply_action(action)
    case action[:type]
    when 'suggest_reply', 'summarize'
      create_private_note(action)
    when 'add_labels'
      add_labels(action)
    when 'faq_reply'
      create_faq_reply(action)
    end
  end

  def conversation
    @conversation ||= account.conversations.find_by!(display_id: params[:conversation_id])
  end

  def agent_bot
    return @agent_bot if defined?(@agent_bot)

    @agent_bot = account.agent_bots.find_by(id: params[:agent_bot_id])
  end

  def create_private_note(action)
    content = action[:content].to_s.strip
    return if content.blank?

    conversation.messages.create!(
      account: account,
      inbox: conversation.inbox,
      sender: agent_bot,
      message_type: :outgoing,
      content: "#{PRIVATE_NOTE_ACTIONS.fetch(action[:type])}:\n\n#{content}",
      private: true
    )

    { type: action[:type], status: 'created_private_note' }
  end

  def add_labels(action)
    labels = Array(action[:labels]).map { |label| label.to_s.strip.downcase }.select(&:present?)
    return if labels.blank?

    labels.each { |label| account.labels.find_or_create_by!(title: label) }
    conversation.add_labels(labels)

    { type: 'add_labels', status: 'applied', labels: labels }
  end

  def create_faq_reply(action)
    content = action[:content].to_s.strip
    return if content.blank?
    return { type: 'faq_reply', status: 'skipped_auto_reply_disabled' } unless ActiveModel::Type::Boolean.new.cast(action[:auto_reply])

    conversation.messages.create!(
      account: account,
      inbox: conversation.inbox,
      sender: agent_bot,
      message_type: :outgoing,
      content: content,
      private: false,
      content_attributes: { openclaw: { action: 'faq_reply' } }
    )

    { type: 'faq_reply', status: 'sent' }
  end
end
