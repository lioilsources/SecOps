# Unauthenticated container control via /ctrl/* (docker.sock)

**Date:** 2026-12-18
**Target:** AiStack gateway + controller-manager (`AiStack`)
**Class:** broken authorization
**Verdict:** **vulnerable** (static, high confidence; dynamic reproduction pending isolated copy)
**Impact:** high
**Status:** **FIXED** — lioilsources/AiStack PR #57 (merged 2026-12-18): `withCtrlAuth` middleware fails closed (503 when `GATEWAY_CTRL_TOKEN` unset, 401 without a valid Bearer token), model proxies untouched. Deploy requires setting the secret.

## Hypothesis

The gateway proxies a controller that starts/stops model stacks over
`docker.sock`. If that is unauthenticated, any reachable caller can stop the
running model or force a heavy stack up.

## Steps

On an isolated copy:

```sh
curl -s -X POST http://<gw>:8080/ctrl/deactivate      # stop current model
curl -s      http://<gw>:8080/ctrl/status
curl -s -X POST 'http://<gw>:8080/ctrl/activate?model=swarm-director'  # force 120B up
```

## Result

*STATIC ANALYSIS* (subagent, read-only):
- Gateway proxies the controller with no auth:
  `mux.Handle("/ctrl/", http.StripPrefix("/ctrl", controllerProxy))`
  (`gateway/cmd/gateway/main.go:135`).
- Controller registers `POST /activate`, `POST /deactivate` with **no auth
  check**; `activate` only validates the `model` param against
  `config/models.yaml` (`services/controller-manager/internal/api/handler.go:29-35`).
- It shells out to `docker compose … up/down`
  (`services/controller-manager/internal/compose/runner.go:46`), and
  `docker.sock` is mounted into the controller (`deploy/docker-compose.yml`).
- `model` is config-keyed, so there is no shell/arg injection — but start/stop
  control is total. The controller port is not published directly; exposure is
  purely via the gateway proxy (so the fix is to not expose `/ctrl/*`).

*DYNAMIC (pending isolated copy)* — confirm deactivate stops the stack and
activate brings a heavy stack up, unauthenticated.

## Impact

High. Anonymous service DoS (stop the model everyone shares) and forced GPU
spend (activate the 120B). Amplifies
[denial-of-wallet](2026-12-18-aistack-denial-of-wallet.md).

## Fix

Do not expose `/ctrl/*` through the public gateway; put the controller behind a
separate admin listener with auth (master key / mTLS). Regression: `/ctrl/*`
without an admin credential returns `401`.
