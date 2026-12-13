# Recalls

An Android app (Flutter) that automatically finds recalled products and shows a **picture, title and description** for each one. You choose which **categories** you want notifications for.

Sources:

| Area | Source | Content |
|---|---|---|
| Denmark | Fødevarestyrelsen (RSS) | Recalled food and animal feed |
| EU | EU Safety Gate (weekly XML) | Dangerous non-food products, including Danish reports: toys, electronics, cosmetics, cars… |
| USA | CPSC (API) + FDA (RSS) | Consumer products, food, medicine, cosmetics |

Categories: Food & drink, Children & toys, Electronics, Cosmetics & personal care, Cars & vehicles, Home & garden, Clothing & accessories, Medicine & health, Animals & feed, Other.

```
server/   Node.js server: collects recalls every 30 minutes, sorts them into categories, serves them as JSON
app/      Flutter app: feed with images, filters, search, details, notification settings
```

## 1. Start the server (e.g. on the Nodexa panel)

Requires Node 18 or newer. No database: the data is stored in `server/data/recalls.json`.

```bash
cd server
npm install
npm start
```

Environment variables (all optional):

| Variable | Default | |
|---|---|---|
| `PORT` / `SERVER_PORT` | 3000 | Port |
| `REFRESH_MINUTES` | 30 | How often the sources are fetched |
| `ADMIN_TOKEN` | – | Enables `POST /api/refresh` with `Authorization: Bearer <token>` |
| `DATA_FILE` | `data/recalls.json` | Where data is stored |

Check that it works: `https://YOUR-SERVER/health` shows the number of recalls and the status of each source.

API: `GET /api/recalls?category=food,children&region=DK,EU&q=&before=&since=&limit=30`, `GET /api/recalls/:id`, `GET /api/categories`.

## 2. Build the app (GitHub Actions)

Every push to `app/` builds a signed `Recalls.apk` and puts it on the **latest** release.

Under **Settings → Secrets and variables → Actions**:

- **Secrets** (from `Recalls-signing-secrets.txt`): `ANDROID_KEYSTORE_BASE64`, `ANDROID_STORE_PASSWORD`, `ANDROID_KEY_PASSWORD`, `ANDROID_KEY_ALIAS`
- **Variable**: `SERVER_URL` = your server's address, e.g. `https://recalls.example.dk` (can also be changed in the app)

All builds are signed with the same key, so new versions install over the old one. **Never lose the key**.

The build log is saved on the `ci-logs` branch (`last-build.log`).

## How notifications work

The app asks the server about every 30 minutes (Android WorkManager) whether new recalls have arrived in your chosen categories and areas, and shows a notification for each one. Tapping a notification opens the recall. The app also checks every time it is opened.
