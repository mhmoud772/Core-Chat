# openclaw_agent.rb
# هذا السكريبت يمثل الوكيل الذكي (OpenClaw) الذي يستقبل رسائل Chatwoot ويرد عليها

require 'webrick'
require 'json'
require 'net/http'
require 'uri'

# ================= Configuration =================
CHATWOOT_API_URL = ENV['CHATWOOT_API_URL'] || 'http://localhost:3000'
CHATWOOT_BOT_TOKEN = ENV['CHATWOOT_BOT_TOKEN'] || 'YOUR_CHATWOOT_BOT_TOKEN'
OPENAI_API_KEY = ENV['OPENAI_API_KEY'] || 'YOUR_OPENAI_API_KEY'
WEBHOOK_PORT = 5050
# =================================================

def call_openai(message_content)
  uri = URI('https://api.openai.com/v1/chat/completions')
  request = Net::HTTP::Post.new(uri)
  request['Content-Type'] = 'application/json'
  request['Authorization'] = "Bearer #{OPENAI_API_KEY}"

  request.body = JSON.dump({
                             'model' => 'gpt-3.5-turbo',
                             'messages' => [
                               {
                                 'role' => 'system',
                                 'content' => 'You are an intelligent support agent (OpenClaw) integrated into Chatwoot. Help the user concisely and professionally.'
                               },
                               {
                                 'role' => 'user',
                                 'content' => message_content
                               }
                             ]
                           })

  response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true) do |http|
    http.request(request)
  end

  result = JSON.parse(response.body)
  result.dig('choices', 0, 'message', 'content') || 'عذراً، لم أتمكن من معالجة طلبك.'
rescue StandardError => e
  puts "Error calling OpenAI: #{e.message}"
  'حدث خطأ في الاتصال بالذكاء الاصطناعي.'
end

def reply_to_chatwoot(account_id, conversation_id, message)
  uri = URI("#{CHATWOOT_API_URL}/api/v1/accounts/#{account_id}/conversations/#{conversation_id}/messages")
  request = Net::HTTP::Post.new(uri)
  request['Content-Type'] = 'application/json'
  request['api_access_token'] = CHATWOOT_BOT_TOKEN

  request.body = JSON.dump({
                             'content' => message,
                             'message_type' => 'outgoing',
                             'private' => false
                           })

  response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: uri.scheme == 'https') do |http|
    http.request(request)
  end
  puts "Replied to Chatwoot Conversation #{conversation_id}: #{response.code}"
end

server = WEBrick::HTTPServer.new(Port: WEBHOOK_PORT)

server.mount_proc '/' do |req, res|
  if req.request_method == 'POST'
    begin
      payload = JSON.parse(req.body)

      # Handle incoming message
      if payload['event'] == 'message_created' && payload['message_type'] == 'incoming'
        puts 'Received message from Chatwoot!'

        conversation_id = payload['conversation']['id']
        account_id = payload['account']['id']
        user_message = payload['content']

        puts "User says: #{user_message}"

        # 1. Ask OpenAI
        ai_response = call_openai(user_message)

        # 2. Reply to Chatwoot
        reply_to_chatwoot(account_id, conversation_id, ai_response)
      end

      res.status = 200
      res.body = 'OK'
    rescue StandardError => e
      puts "Error processing webhook: #{e.message}"
      res.status = 500
    end
  else
    res.status = 200
    res.body = 'OpenClaw AI Agent is running!'
  end
end

trap('INT') { server.shutdown }

puts "🚀 OpenClaw Support Agent Webhook is listening on port #{WEBHOOK_PORT}..."
server.start
