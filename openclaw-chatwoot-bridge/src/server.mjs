import crypto from 'node:crypto';
import http from 'node:http';

const PORT = Number.parseInt(process.env.PORT || '8088', 10);
const CHATWOOT_BASE_URL = (process.env.CHATWOOT_BASE_URL || 'http://rails:3000').replace(/\/$/, '');
const CHATWOOT_API_ACCESS_TOKEN = process.env.CHATWOOT_API_ACCESS_TOKEN || '';
const OPENCLAW_ACTIONS_SECRET = process.env.OPENCLAW_ACTIONS_SECRET || '';
const AUTO_REPLY_ENABLED = process.env.AUTO_REPLY_ENABLED !== 'false';
const DEFAULT_REPLY =
  process.env.DEFAULT_REPLY || 'تم استلام رسالتك، سأراجع طلبك وأساعدك الآن.';

const processedMessageIds = new Set();

function readBody(request) {
  return new Promise((resolve, reject) => {
    let body = '';
    request.setEncoding('utf8');
    request.on('data', chunk => {
      body += chunk;
      if (body.length > 1024 * 1024) {
        request.destroy();
        reject(new Error('request_body_too_large'));
      }
    });
    request.on('end', () => resolve(body));
    request.on('error', reject);
  });
}

function sendJson(response, statusCode, payload) {
  response.writeHead(statusCode, {
    'content-type': 'application/json; charset=utf-8',
    'cache-control': 'no-store',
  });
  response.end(JSON.stringify(payload));
}

function conversationDisplayId(payload) {
  return payload.conversation?.id || payload.conversation?.display_id || payload.conversation_id;
}

function accountId(payload) {
  return payload.account?.id || payload.account_id || payload.conversation?.account_id;
}

function shouldProcess(payload) {
  if (payload.event !== 'message_created') return false;
  if (payload.private) return false;
  if (payload.message_type !== 'incoming') return false;
  if (!payload.id || processedMessageIds.has(payload.id)) return false;

  return true;
}

async function postChatwootActions(payload, reply) {
  const body = JSON.stringify({
    conversation_id: conversationDisplayId(payload),
    actions: [
      {
        type: 'faq_reply',
        content: reply,
        auto_reply: AUTO_REPLY_ENABLED,
      },
      {
        type: 'add_labels',
        labels: ['openclaw', 'ai-handled'],
      },
    ],
  });

  const signature = crypto.createHmac('sha256', OPENCLAW_ACTIONS_SECRET).update(body).digest('hex');
  const response = await fetch(`${CHATWOOT_BASE_URL}/api/v1/accounts/${accountId(payload)}/openclaw/actions`, {
    method: 'POST',
    headers: {
      'content-type': 'application/json',
      'x-openclaw-signature': `sha256=${signature}`,
    },
    body,
  });

  if (!response.ok) {
    throw new Error(`openclaw_actions_failed:${response.status}:${await response.text()}`);
  }

  return response.json();
}

async function postChatwootApiMessage(payload, reply) {
  if (!CHATWOOT_API_ACCESS_TOKEN) {
    throw new Error('CHATWOOT_API_ACCESS_TOKEN is required when OPENCLAW_ACTIONS_SECRET is not configured');
  }

  const body = JSON.stringify({
    content: reply,
    message_type: 'outgoing',
    private: false,
    content_attributes: {
      openclaw: {
        bridge: true,
        source_message_id: payload.id,
      },
    },
  });

  const response = await fetch(
    `${CHATWOOT_BASE_URL}/api/v1/accounts/${accountId(payload)}/conversations/${conversationDisplayId(payload)}/messages`,
    {
      method: 'POST',
      headers: {
        'api_access_token': CHATWOOT_API_ACCESS_TOKEN,
        'content-type': 'application/json',
      },
      body,
    }
  );

  if (!response.ok) {
    throw new Error(`chatwoot_api_failed:${response.status}:${await response.text()}`);
  }

  return response.json();
}

async function handleWebhook(request, response) {
  const rawBody = await readBody(request);
  const payload = JSON.parse(rawBody || '{}');

  if (!shouldProcess(payload)) {
    sendJson(response, 200, { ok: true, skipped: true });
    return;
  }

  processedMessageIds.add(payload.id);
  const reply = DEFAULT_REPLY;
  const result = OPENCLAW_ACTIONS_SECRET
    ? await postChatwootActions(payload, reply)
    : await postChatwootApiMessage(payload, reply);

  sendJson(response, 200, { ok: true, result });
}

const server = http.createServer(async (request, response) => {
  try {
    if (request.method === 'GET' && request.url === '/healthz') {
      sendJson(response, 200, { ok: true });
      return;
    }

    if (request.method === 'POST' && request.url === '/chatwoot/webhook') {
      await handleWebhook(request, response);
      return;
    }

    sendJson(response, 404, { error: 'not_found' });
  } catch (error) {
    console.error(error);
    sendJson(response, 500, { error: error.message });
  }
});

server.listen(PORT, '0.0.0.0', () => {
  console.log(`OpenClaw Chatwoot bridge listening on ${PORT}`);
  console.log(`Chatwoot base URL: ${CHATWOOT_BASE_URL}`);
});
