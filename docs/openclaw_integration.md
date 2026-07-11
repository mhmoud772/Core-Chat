# OpenClaw Integration

This integration exposes a narrow, signed callback surface for OpenClaw.

## Configuration

Set a shared secret on the Chatwoot server:

```bash
OPENCLAW_WEBHOOK_SECRET=change-me
```

OpenClaw must sign the raw request body with HMAC SHA256 and send it as:

```text
X-Openclaw-Signature: sha256=<hex_digest>
```

## Conversation Actions

Endpoint:

```text
POST /api/v1/accounts/:account_id/openclaw/actions
```

Example payload:

```json
{
  "conversation_id": 42,
  "agent_bot_id": 7,
  "actions": [
    {
      "type": "suggest_reply",
      "content": "Thanks for reaching out. Could you share your order number?"
    },
    {
      "type": "summarize",
      "content": "The customer cannot access their account after password reset."
    },
    {
      "type": "add_labels",
      "labels": ["account-access", "priority"]
    },
    {
      "type": "faq_reply",
      "content": "You can reset your password from the login screen.",
      "auto_reply": true
    }
  ]
}
```

Allowed behavior:

- `suggest_reply` creates a private note only.
- `summarize` creates a private note only.
- `add_labels` creates missing account labels and applies them to the conversation.
- `faq_reply` sends a public reply only when `auto_reply` is explicitly true.

## DevOps Read-Only Status

Endpoint:

```text
GET /api/v1/accounts/:account_id/openclaw/devops
```

Returns Rails, database, Redis, and Sidekiq status without reading host logs or executing shell commands.

## Approved DevOps Commands

Endpoint:

```text
POST /api/v1/accounts/:account_id/openclaw/devops/approve_command
```

Example payload:

```json
{
  "command": "restart_worker"
}
```

This endpoint returns an allowlisted command string for an operator or external automation runner to execute. Chatwoot does not execute shell commands from the Rails web process.
