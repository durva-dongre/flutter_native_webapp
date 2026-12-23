# TapApp

TapApp is a Flutter web app for students. A student opens a link in WhatsApp (the link signs them in), picks their name if the phone has several children, and then does one activity at a time: watch a video, make and send a photo or video, take a quiz, and see the feedback. Points are saved on the server. v1 runs in the WhatsApp browser on Android phones. v1.1 adds desktop and audio (see [v1.1 scope](v1.1-scope.md)).

**Status, 14 December 2026.** Some pages below describe the earlier prototype (profile, onboarding, XP, gems, streak). [Known gaps](known-gaps.md) says which parts changed. For what v1 does, start with [v1 requirements](v1-requirements.md) and [To do](todo.md).

This documentation covers the complete system implemented in this repository:

- **Flutter app:** screens, Riverpod providers, repositories, local cache, and bundled learning content.
- **Cloudflare Worker:** public API gateway, JWT validation, CORS, and rate limiting. The `worker/` folder in this repo is the old prototype Worker. The Worker that v1 uses is not in this repo.
- **Frappe backend:** authentication, profiles, learner progress, achievements, weekly windows, jobs, and DocTypes.

## System at a glance

```mermaid
flowchart LR
  S[Student] --> F[Flutter app]
  F -->|HTTPS + bearer token| W[Cloudflare Worker]
  W -->|Proxy request| B[Frappe API]
  F -->|Hive cache| C[Device storage]
  F -->|Bundled JSON and images| A[Flutter assets]
  B --> D[(Frappe database)]
```

The Flutter app calls the Worker URL defined in `lib/core/constants/app_constants.dart`. It does not call Frappe directly.

## Read this first

| Goal                                      | Page                                                |
| ----------------------------------------- | --------------------------------------------------- |
| Run the project locally                   | [Getting Started](getting-started.md)               |
| Know what v1 must do, and why | [v1 requirements](v1-requirements.md) |
| See what is done and what is open | [To do](todo.md) and [Known gaps](known-gaps.md) |
| Understand the WhatsApp link login | [WhatsApp link login](whatsapp-link-login.md) |
| Plan v1.1 (desktop and audio) | [v1.1 scope](v1.1-scope.md) |
| Audio (speaker icon) | [Audio](audio.md) |
| See where the Figma and the app differ | [Figma UI gaps](figma-ui-gaps.md) |
| Check what must be ready for production | [Production readiness](production-readiness.md) |
| See texts that are in the copy sheet but not in the app | [Texts not in the app](texts-not-in-app.md) |
| Ask the backend developer for texts and API changes | [Backend requests](backend-requests-copy-and-api.md) |
| Understand ownership and data flow        | [Architecture](architecture.md)                     |
| Look up a code such as R-40, O-9 or GP3   | [Codes](codes.md)                                   |
| See how the TAP backend works today       | [System understanding](system-understanding.md)     |
| Understand the proposed content files     | [Content specification](content-spec.md)            |
| Start building in a new chat              | [Build bootstrap](build-bootstrap.md)               |
| Fix `tapapp` before it moves to `frappe_tap` | [tapapp changes](tapapp-changes.md)              |
| See the calls between the app and the Worker | [API contract](api-contract.md)                  |
| See the v1 tasks and effort               | [v1 task breakdown](v1-task-breakdown.md)           |
| Change screens, providers, or caching     | [Frontend](frontend.md)                             |
| Understand onboarding and classroom rules | [Learning Flows](learning-flows.md)                 |
| Call the prototype Worker from Postman (old, before v1) | [API Reference](api-reference.md) |
| Maintain Frappe jobs and DocTypes         | [Frappe Backend](frappe-backend.md)                 |
| Add a course, language, flow, or image    | [Content and Assets](content-and-assets.md)         |
| Release the app and Worker                | [Deployment](deployment.md)                         |
| Test or diagnose production behavior      | [Testing and Operations](testing-and-operations.md) |

## Source of truth

When documentation and code disagree, use this order:

1. The API Reference v7 and the API Contract in `~/Documents/TAP/Requirements/v1/` for the public HTTP contract of the Worker v1 uses. (`worker/src/routes.js` in this repo is the old prototype Worker.)
2. Flutter repositories in the repositories under `lib/domain/` and `lib/features/*/data/` for payloads consumed by the app.
3. Deployed Frappe methods for backend behavior.
4. This documentation.

Update the related page whenever one of those contracts changes.
