# Fiche individuelle — @Gwendy9

## Rôle(s)

API

## Ce que j'ai livré

| PR | Titre | Issue fermée |
|---|---|---|
| #2 | chore(team): add Gwendy9 as api | #1 |

## Les reviews que j'ai faites

| PR relue | Ce que j'ai vérifié / proposé |
|---|---|
| | |

## Une difficulté rencontrée et comment je l'ai résolue

La branche devait être poussée avant la création de la PR. J'ai créé un commit dédié, puis configuré son suivi avec `origin`.

## Ce que j'ai appris d'un autre rôle

La contribution collective nécessite que chaque membre mette à jour sa propre ligne dans `EQUIPE.md`, son entrée dans `CODEOWNERS` et sa fiche individuelle.

## Score `./scripts/check.sh <mon rôle>` en fin d'atelier

```text
━━ Rôle API (api/)
  ✅ Image localhost:5000/pipeline-api:1.0.0 construite
  ✅ L'image tourne avec un utilisateur non-root (USER 10001)
  ✅ Dockerfile multi-stage (≥ 2 FROM)
  ✅ Image < 200 Mo (actuellement 186 Mo)
  ✅ HEALTHCHECK présent dans l'image
  ✅ GET /healthz → 200 {"status": "ok"}
  ✅ POST /upload → 202 + job_id
  ✅ GET /status/<id> → 200 (et 404 si inconnu)
  ✅ GET /metrics expose uploads_total, http_requests_total, upload_bytes
  ✅ Tests unitaires api/ (pytest)

━━ Score
  api     10 / 10
```
