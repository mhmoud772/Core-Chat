class Integrations::Openclaw::DevopsService
  APPROVED_COMMANDS = {
    'restart_web' => 'docker compose restart rails',
    'restart_worker' => 'docker compose restart sidekiq',
    'restart_all' => 'docker compose restart',
    'pull_images' => 'docker compose pull',
    'run_migrations' => 'bundle exec rails db:migrate'
  }.freeze

  def status
    {
      rails: rails_status,
      database: database_status,
      redis: redis_status,
      sidekiq: sidekiq_status
    }
  end

  def approve_command(command_name)
    command = APPROVED_COMMANDS[command_name.to_s]
    return { status: 'rejected', reason: 'command_not_allowed' } if command.blank?

    {
      status: 'approved',
      command: command,
      note: 'Command is allowlisted but must be executed outside the Rails web process.'
    }
  end

  private

  def rails_status
    {
      status: 'ok',
      environment: Rails.env,
      version: Chatwoot.config[:version]
    }
  end

  def database_status
    ActiveRecord::Base.connection.execute('SELECT 1')
    { status: 'ok' }
  rescue StandardError => e
    { status: 'error', error: e.class.name }
  end

  def redis_status
    Redis::Alfred.with(&:ping)
    { status: 'ok' }
  rescue StandardError => e
    { status: 'error', error: e.class.name }
  end

  def sidekiq_status
    return { status: 'unavailable', reason: 'sidekiq_not_loaded' } unless defined?(Sidekiq::Stats)

    stats = Sidekiq::Stats.new
    {
      status: 'ok',
      enqueued: stats.enqueued,
      failed: stats.failed,
      processed: stats.processed,
      scheduled_size: stats.scheduled_size,
      retry_size: stats.retry_size,
      dead_size: stats.dead_size
    }
  rescue StandardError => e
    { status: 'error', error: e.class.name }
  end
end
