# openclaw_devops.rb
# هذا السكريبت يمثل الوكيل التقني (OpenClaw DevOps) لمراقبة وصيانة الخادم

def check_and_restart_containers
  puts "[#{Time.now}] 🔍 بدء فحص حالة حاويات Chatwoot..."
  
  # نفترض أننا نستخدم docker-compose
  # نقوم بفحص الحاويات التي توقفت عن العمل (Exited)
  exited_containers = `docker ps -a --filter "status=exited" --format "{{.Names}}"`.split("\n")
  
  if exited_containers.empty?
    puts "✅ جميع الحاويات تعمل بشكل سليم."
  else
    puts "⚠️ تم اكتشاف حاويات متوقفة: #{exited_containers.join(', ')}"
    exited_containers.each do |container|
      puts "🔄 جاري محاولة إعادة تشغيل الحاوية: #{container}..."
      restart_result = `docker restart #{container}`
      puts "نتيجة إعادة التشغيل: #{restart_result.strip}"
    end
  end
end

def monitor_logs_for_errors
  puts "[#{Time.now}] 📊 فحص أخطاء Sidekiq (Workers)..."
  # جلب آخر 50 سطر من مسار sidekiq والبحث عن Error
  logs = `docker logs --tail 50 chatwoot-worker 2>&1`
  if logs.downcase.include?('error') || logs.downcase.include?('exception')
    puts "🚨 تنبيه: تم رصد أخطاء في الـ Worker (Sidekiq)!"
    # يمكن للوكيل هنا إرسال إشعار إلى Slack أو تيلجرام
  else
    puts "✅ لا توجد أخطاء حرجة في الـ Worker."
  end
rescue => e
  puts "لم أتمكن من قراءة Logs حاوية chatwoot-worker: #{e.message}"
end

puts "🛡️ بدء عمل وكيل OpenClaw DevOps (وضع المراقبة)..."

loop do
  check_and_restart_containers
  monitor_logs_for_errors
  
  puts "💤 سأنتظر لمدة 60 ثانية قبل الفحص القادم..."
  sleep 60
end
