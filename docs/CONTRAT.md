# 📜 Contrat d'interface — v1

> Source de vérité partagée par l'API, le worker, la plateforme et la CI.
> À remplir **ensemble** en séquence 0, puis à valider dans l'issue « Contrat d'interface v1 »
> (template `📜 Contrat d'interface`). Toute modification ultérieure passe par une PR relue
> par les rôles concernés.
>
> Validé par : API ☐ · Worker ☑ · Plateforme ☐ · CI & Ops ☐

## Ressources AWS (Floci)

| Élément | Valeur |
|---|---|
| Endpoint (dans le réseau Docker) | `http://floci:4566` |
| Région | `us-east-1` |
| Bucket S3 | `uploads` |
| Queue SQS | `jobs` |
| Dead-letter queue | `jobs-dlq`, `maxReceiveCount=3` (prévu, création à implémenter) |
| Table DynamoDB | `results`, clé de partition `job_id` (type `S`) |
| Clé S3 d'un fichier | `<job_id>/<filename>` |

## Message SQS (JSON, publié par l'API)

```json
{
  "job_id": "identifiant-du-job",
  "bucket": "uploads",
  "key": "identifiant-du-job/nom-du-fichier",
  "submitted_at": "2026-12-15T10:00:00+00:00"
}
```

`submitted_at` correspond à la date UTC de soumission, au format ISO 8601.

## Item DynamoDB (`results`)

| Attribut | Type | Écrit par | Remarque |
|---|---|---|---|
| `job_id` | S | API et Worker | Clé de partition |
| `status` | S | API et Worker | `PENDING`, `DONE` ou `FAILED` |
| `filename` | S | API et Worker | Nom sécurisé du fichier |
| `submitted_at` | S | API | Date de soumission au format ISO 8601 |
| `processed_at` | S | Worker | Date réelle de fin du traitement au format ISO 8601 |
| `lines` | N | Worker | Nombre de lignes |
| `words` | N | Worker | Nombre de mots |
| `bytes` | N | Worker | Taille du fichier en octets |
| `sha256` | S | Worker | Empreinte SHA-256 du fichier |
| `error` | S | Worker | Message d'erreur en cas d'échec |

## API HTTP (port 8000)

| Route | Requête | Réponses |
|---|---|---|
| `POST /upload` | Fichier dans le champ `file` de `multipart/form-data` (maximum 10 Mo) | `202 Accepted` avec `{ "job_id": "..." }`, `400 Bad Request` si le fichier manque, `413 Request Entity Too Large` si le fichier dépasse la limite |
| `GET /status/<job_id>` | Identifiant du job dans l'URL | `200 OK` avec le statut et les résultats du traitement, `404 Not Found` si le job n'existe pas |
| `GET /healthz` | Aucune | `200 OK` si Floci est accessible, `503 Service Unavailable` sinon |
| `GET /metrics` | Aucune | `200 OK`, métriques au format Prometheus |

## Gestion des erreurs du worker

| Cas | Décision |
|---|---|
| Succès | Enregistrer les résultats dans DynamoDB avec `status=DONE`, puis supprimer le message de SQS. |
| Fichier S3 absent | Enregistrer `status=FAILED` et un message dans `error`, puis supprimer le message SQS. |
| Message illisible ou erreur temporaire | Ne pas supprimer le message ; le rendre à nouveau disponible pour traitement. Après le nombre maximal de réceptions configuré, SQS le déplace vers `jobs-dlq`. |

> La limite de 3 réceptions est prévue, mais la configuration effective de la DLQ reste à implémenter.

## Métriques Prometheus

| Service | Port | Métriques prévues |
|---|---|---|
| API | 8000 | `uploads_total` (Counter), `http_requests_total` (Counter, labels `route`, `code`), `upload_bytes` (Histogram) |
| Worker | 9100 | `jobs_processed_total` (Counter), `jobs_failed_total` (Counter), `job_processing_seconds` (Histogram) |


**Collecte Prometheus :**
- Intervalle de collecte prévu : 5 secondes.
- Intervalle d'évaluation : 15 secondes.
- Cibles prévues en Compose : `api:8000` et `worker:9100`.
- Cibles prévues en Swarm : `tasks.api` et `tasks.worker`.
- La configuration effective des collectes API et Worker reste à implémenter.

## Configuration commune

| Variable | Défaut |
|---|---|
| `AWS_ENDPOINT_URL` | `http://floci:4566` |
| `AWS_DEFAULT_REGION` | `us-east-1` |
| `AWS_ACCESS_KEY_ID` | `test` en Compose ; Docker secret en Swarm (intégration à faire) |
| `AWS_SECRET_ACCESS_KEY` | `test` en Compose ; Docker secret en Swarm (intégration à faire) |
| `BUCKET_NAME` | `uploads` |
| `QUEUE_NAME` | `jobs` |
| `TABLE_NAME` | `results` |

**Secrets Docker :**

| Secret | Nom du fichier | Chemin de lecture |
|---|---|---|
| Clé d'accès AWS | `aws_access_key_id` | `/run/secrets/aws_access_key_id` |
| Clé secrète AWS | `aws_secret_access_key` | `/run/secrets/aws_secret_access_key` |

- En Docker Compose, les identifiants utilisent les variables `AWS_ACCESS_KEY_ID` et `AWS_SECRET_ACCESS_KEY`.
- En Docker Swarm, les secrets sont déclarés comme secrets externes.
- L'application privilégie le fichier secret lorsqu'il existe, puis utilise la variable d'environnement en solution de repli.
- L'intégration effective des secrets dans les services Swarm reste à implémenter.
