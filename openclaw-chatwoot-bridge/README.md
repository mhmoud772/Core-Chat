# OpenClaw Chatwoot Bridge

Receives Chatwoot Agent Bot webhooks and sends a first automatic reply back to Chatwoot.

## Endpoints

- `GET /healthz`
- `POST /chatwoot/webhook`

## Environment

- `CHATWOOT_BASE_URL`: internal Chatwoot URL, for Docker Compose use `http://rails:3000`.
- `CHATWOOT_API_ACCESS_TOKEN`: required when using the stock Chatwoot Docker image.
- `OPENCLAW_ACTIONS_SECRET`: optional, uses the custom `/openclaw/actions` endpoint when your Chatwoot image includes it.
- `AUTO_REPLY_ENABLED`: defaults to `true`.
- `DEFAULT_REPLY`: default Arabic reply sent to the customer.

## Chatwoot Agent Bot URL

When this container is on the `chatwoot-develop_default` network:

```text
http://openclaw-chatwoot-bridge:8088/chatwoot/webhook
```
