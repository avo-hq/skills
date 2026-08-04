---
name: avo-rest-api
description: Expose a JSON REST API over your Avo resources with the `avo-api` add-on — list/read/create/update/delete, reusing each resource's fields, view visibility, and Pundit policies. Controllers are generated per resource (`rails generate avo_api:generate`) and the API is closed until you implement `setup_authentication` yourself — the gem ships no token store, so the credential scheme (Bearer, HTTP Basic, API key, public) is yours, and you must also resolve `current_user` or every policy scope gets `nil`. Use when the user wants to expose a JSON API for a mobile app, let an external service or SPA read/write records over HTTP, add a REST API on top of the admin's resources, authenticate API clients with a token or API key, give the frontend an API backed by the admin, ship a public read-only API for a resource, or build a webhook/integration that pulls records — whether they say it in Avo terms (`mount_avo_api`, `avo-api`, `avo_api:generate`, `setup_authentication`, `BaseResourcesController`) or plain terms ("programmatic access to my models", "server-to-server access to admin data", "an API for the mobile app").
allowed-tools: Read, Edit, Write, Glob, Grep, Bash, WebFetch
metadata:
  requires-gem: avo-api — paid add-on (https://avohq.io/addons/api)
---

# Avo REST API

The `avo-api` add-on serves a JSON REST API from your Avo resources — the resources you already built for the admin panel become available over HTTP (index, show, create, update, delete). It reuses each resource's field definitions, per-view visibility, and Pundit policies, so the API's shape follows the admin's.

The API is **closed by default, and you supply the security yourself**. The gem ships **no token model, no Bearer handling, and no permission matrix**: `setup_authentication` raises until you override it, and authorization is your existing Pundit policies. The two things that trip people up are that **routes only exist for generated controllers**, and that authenticating a request does **not** set `current_user` — do both or the API is either invisible or handing every policy scope a `nil` user.

- **Gem:** `avo-api`, from the private gem server (`packager.dev`). **Paid add-on** ([avohq.io/addons/api](https://avohq.io/addons/api)) — state this up front when scoping the work.
- **No migration, no initializer block.** Nothing to migrate and no `Avo::Api.configure` — the whole surface is `mount_avo_api` in `config/routes.rb` plus the controllers you generate.
- **Where you write code:** `app/controllers/avo/api/resources/v1/base_resources_controller.rb` (auth, CSRF, global overrides) and the per-resource controllers beside it.

## Docs

Authoritative docs — fetch on demand (prefer the raw `.md`) rather than guessing, and verify every option/path name against the docs or the app's installed `avo-api` source before writing it:

- Docs map (discover any Avo page): https://docs.avohq.io/4.0/docs-map.md
- REST API (the whole feature — install, mount, auth, `current_user`, authorization, request/response): https://docs.avohq.io/4.0/rest-api.md
- Authorization (Pundit policies and scopes are what gate the API): https://docs.avohq.io/4.0/authorization.md
- Authentication (`config.current_user_method` — what the policies actually receive): https://docs.avohq.io/4.0/authentication.md

Read the REST API page before implementing anything beyond a stock install. Verify against the app's installed `avo-api` source too — the gem is young, and earlier drafts of this feature described a built-in token store and permission matrix that **do not exist**.

## Install

Three steps, in order. Skipping the generator or mis-mounting the engine are the two failures that break everything downstream.

### 1. Add the gem

```ruby
# Gemfile
gem "avo-api", source: "https://packager.dev/avo-hq/"
```

```bash
bundle install
```

The private gem server needs a Gem Server Token to bundle — that's the **avo-setup** skill (`BUNDLE_PACKAGER__DEV`, `bundle config`, host secrets). Hand off if `bundle install` 403s.

### 2. Generate the controllers (REQUIRED — not optional)

```bash
rails generate avo_api:generate              # all resources, plus BaseResourcesController
rails generate avo_api:generate --version v2 # namespace under v2 instead of v1
```

This writes one controller per Avo resource into `app/controllers/avo/api/resources/v1/`, plus the `BaseResourcesController` they all inherit from — that base class is where authentication and any global customization go.

**The API's routes are drawn by globbing `app/controllers/avo/api/resources/*`.** No generated controllers ⇒ that directory doesn't exist ⇒ the glob returns nothing ⇒ **no routes at all** and every request 404s. There is no catch-all controller. The same applies to resources added later: generate a controller for each new one or it stays unreachable.

### 3. Mount the engine

```ruby
# config/routes.rb
Rails.application.routes.draw do
  mount_avo_api                       # mounts at /api by default

  authenticate :user do
    mount_avo
  end
end
```

`mount_avo_api` must sit **outside and before** any `authenticate :user do … end` block — see Gotchas. It forwards any option Rails' `mount` accepts:

```ruby
mount_avo_api at: "#{Avo.configuration.root_path}/api"     # e.g. /admin/api
mount_avo_api at: "/api", constraints: { subdomain: "api" } # api subdomain only
mount_avo_api do
  get "health", to: "health#check"                          # custom routes inside the engine
end
```

## When this applies

Reach for this skill when the request is "let something outside the admin **read or write** my records over HTTP" — a mobile app, an SPA, a partner service, a webhook, an internal integration:

| Request (Avo-shaped or plain) | What it maps to |
| --- | --- |
| "Expose a JSON API for the mobile app / SPA" | Install + generate + `mount_avo_api` + a `setup_authentication` |
| "API tokens for third-party access", "server-to-server access" | A Bearer or API-key scheme **you write** in `setup_authentication` — the gem ships none |
| "Public read-only API for a resource" | `skip_before_action :setup_authentication` on that one controller (mind the `nil` user) |
| "Let an internal service read admin data with our existing auth" | `setup_authentication` (HTTP Basic / API key) + a resolved `current_user` |
| "Webhook/integration that pulls records" | Auth + a Pundit `Scope` that limits what the client sees |
| "Restrict what a client can read or write" | Pundit policy **scopes** on the resource (not an API-side grant list) |
| "Shape which fields the API returns" | The resource's own view visibility (`only_on:`/`hide_on:`) |

Boundaries: **which fields exist and how they render** is the resource definition (**avo-fields** / **avo-resources**); **`config.current_user_method`** itself is **avo-authentication**; **writing the Pundit policies and scopes** is **avo-authorization**; **bundling the paid gem** is **avo-setup**. This skill owns the API surface, the mount, and wiring auth + `current_user` into the API controllers.

## Workflow

### Endpoints

Each **generated** resource controller gets standard RESTful endpoints under `resources/v1`, keyed by the resource's `route_key` (e.g. `teams`, `blog_posts`, `product_categories`). For a `teams` resource at the default `/api` mount:

```
GET    /api/resources/v1/teams          # index (paginated, sortable)
POST   /api/resources/v1/teams          # create
GET    /api/resources/v1/teams/:id      # show
PATCH  /api/resources/v1/teams/:id      # update (partial)
PUT    /api/resources/v1/teams/:id      # update (full)
DELETE /api/resources/v1/teams/:id      # destroy
```

There is **no association-traversal endpoint** — `/:id/members` is not routed. To expose an association's records, hit the target resource's own index and filter, or add a custom route inside the `mount_avo_api` block.

### Reading

**Index** returns records visible on the `:index` view plus a `pagination` block. Query params: `page` (default `1`), `per_page` (default `config.per_page`), `sort_by` (field), `sort_direction` (`asc`/`desc`).

```bash
curl "https://example.com/api/resources/v1/teams?page=2&per_page=10&sort_by=name&sort_direction=asc" \
  -H "Authorization: Bearer <token>"
```

**Show** returns one record with fields visible on the `:show` view, looked up **through the policy scope** — a record outside the scope is `404`, not `403`.

Field values are serialized by type:

| Field type | Shape |
| --- | --- |
| Text, number, boolean, date/datetime | The raw value |
| `belongs_to` | `{ "id": 5, "label": "John Doe" }` |
| `has_many`, `has_one` | `{ "count": 12 }` (or `{ "id": 5 }` for a single loaded record) |
| `file`, `files` | `{ "filename": …, "content_type": …, "byte_size": …, "url": … }` |

Shape the response per view with the resource's own visibility — a field `hide_on: :index` is absent from the index response, `only_on: :show` appears only in show. File `url`s are the **standard attachment URL**: permanent, unsigned, and fetchable by anyone who obtains one — weigh that before exposing attachments to clients you don't control.

### Writing

Send field data under the resource's **singular** key, as JSON. `belongs_to` is written as the foreign key (`"admin_id": 5`).

```bash
curl -X POST https://example.com/api/resources/v1/teams \
  -H "Authorization: Bearer <token>" -H "Content-Type: application/json" \
  -d '{ "team": { "name": "Mobile Team", "url": "https://mobile.example.com", "admin_id": 5 } }'
```

- **Create** → `201 Created`, record serialized on `:show`.
- **Update** (`PATCH` partial / `PUT` full) → `200 OK`, updated record on `:show`.
- **Delete** → `200 OK` with a message.
- **Validation failure** → `422 Unprocessable Entity` with `{ "errors": { field: [...] }, "message": … }`.

Status codes: `200` ok · `201` created · `302` a policy **method** denied the action (a redirect, not JSON — see Gotchas) · `401` unauthenticated · `404` not found, out of policy scope, **or the `avo-api` feature isn't on the license** · `422` validation errors.

### Custom controllers

`avo_api:generate` already wrote them all. Two narrower generators exist for later use:

```bash
rails generate avo_api:controller User     # one controller, for a resource added later
rails generate avo_api:controllers         # all resources, WITHOUT the base controller
```

`avo_api:controllers` generates controllers that inherit `BaseResourcesController` but **does not create that class** — run `avo_api:generate` (which invokes it and then exports the base controller). Naming follows Rails: `Avo::Resources::BlogPost` → `Avo::Api::Resources::V1::BlogPostsController`.

Put anything that should apply everywhere in **`BaseResourcesController`** — every resource controller inherits it. Overridable hooks: the actions `index` / `show` / `create` / `update` / `destroy`; result callbacks `create_success_action` / `create_fail_action` / `update_*` / `destroy_*`; serialization `serialize_records(resources, view)` / `serialize_record(resource, view)` / `serialize_field_value(field)`; and auth `setup_authentication` / `self.setup_csrf_protection`. Call `super` and adjust, or replace outright.

```ruby
# app/controllers/avo/api/resources/v1/users_controller.rb
module Avo::Api::Resources::V1
  class UsersController < BaseResourcesController
    def create_success_action
      render json: { record: serialize_record(@resource, :show),
                     message: "Welcome! Your account has been created." },
             status: :created
    end
  end
end
```

**CSRF:** API controllers use Rails' `:null_session` strategy by default (correct for stateless clients). Override per controller to change it:

```ruby
def self.setup_csrf_protection
  protect_from_forgery with: :exception   # or leave empty to disable entirely
end
```

## Authentication & authorization

Two separate jobs, and the second is the one people skip. **Authentication** decides whether the request is allowed in at all; **authorization** — your existing Pundit policies — decides what it may see. Pundit runs against `Avo::Current.user`, and authenticating a request does **not** set that.

### Authentication — `setup_authentication`

There is exactly one extension point. `BaseResourcesController#setup_authentication` **raises by default**, so every request is `401 Unauthorized` with `{ "error": "Unauthorized" }` until you override it. Raise `Avo::Api::AuthenticationError` anywhere in the hook to reject a request with that same response.

The gem ships **no token model, no `Authorization: Bearer` handling, and no API-key store** — the credential scheme is yours to write.

### Setting `current_user` (do not skip)

`Avo::Current.user` is assigned from whatever [`config.current_user_method`](https://docs.avohq.io/4.0/authentication.md) resolves to, **evaluated in the controller instance**. With the default `config.current_user_method = :current_user`, the API controller's own `current_user` method is what Pundit receives — so override it:

```ruby
# app/controllers/avo/api/resources/v1/base_resources_controller.rb
module Avo::Api::Resources::V1
  class BaseResourcesController < ResourcesController
    def setup_authentication
      token = request.headers["Authorization"].to_s.delete_prefix("Bearer ")
      @api_user = User.find_by(api_token: token) if token.present?

      raise Avo::Api::AuthenticationError if @api_user.nil?
    end

    # This is what `config.current_user_method` resolves to,
    # and therefore what Pundit receives.
    def current_user
      @api_user
    end
  end
end
```

**Assigning `Avo::Current.user` directly does not work.** `setup_authentication` runs *before* Avo's `init_app` callback, and `init_app` then overwrites `Avo::Current.user` with whatever `config.current_user_method` returns — so the assignment is silently discarded. Always go through `current_user`.

A global `config.current_user_method do … end` block works too, but it's evaluated for the admin UI as well, so you'd have to branch on the request. Overriding `current_user` in the API controller keeps the two paths separate.

Other schemes:

```ruby
# HTTP Basic with Devise — `sign_in(user, store: false)` makes `current_user`
# return the user for the rest of the request, so no override is needed.
def setup_authentication
  raise Avo::Api::AuthenticationError unless authenticate_with_http_basic do |email, password|
    user = User.find_by(email: email)
    user&.valid_password?(password) ? sign_in(user, store: false) : false
  end
end

# Shared API key — identifies no particular user, so pick the account to act as,
# or your policies get `nil`.
def setup_authentication
  provided = request.headers["Authorization"].to_s.delete_prefix("ApiKey ")
  unless ActiveSupport::SecurityUtils.secure_compare(provided, ENV.fetch("API_KEY"))
    raise Avo::Api::AuthenticationError
  end
end

def current_user
  @current_user ||= User.find_by!(email: "integration@example.com")
end
```

Public, unauthenticated reads for one resource — skip the callback (and see the `nil`-user gotcha):

```ruby
# app/controllers/avo/api/resources/v1/users_controller.rb
module Avo::Api::Resources::V1
  class UsersController < BaseResourcesController
    skip_before_action :setup_authentication
  end
end
```

### Authorization — your Pundit policies

Nothing API-specific to configure: the same `Scope` classes and policy methods that protect the admin panel filter the API.

- **Index** resolves through the resource's `Scope`, so a client sees only the records it may see.
- **Show / update / destroy** look the record up through that same scope, so an out-of-scope record is **`404`**, not `403` — the API doesn't confirm it exists.

```ruby
# app/policies/comment_policy.rb
class CommentPolicy < ApplicationPolicy
  class Scope < ApplicationPolicy::Scope
    def resolve
      user.admin? ? scope.all : scope.where(user:)
    end
  end
end
```

Scoping requires **all** of the following — if any is missing the query is **not** scoped and every record is returned:

| Requirement | Where |
| --- | --- |
| The `avo-authorization` add-on installed | `Gemfile` |
| That feature enabled on your license | Your Avo plan |
| An authorization client configured | `config.authorization_client = :pundit` |
| A user resolved by `config.current_user_method` | See above |

Policy **scopes** are the reliable lever. Policy **methods** (`index?`, `update?`, …) returning `false` raise `Avo::NotAuthorizedError`, which Avo handles with a flash and a **302 redirect** — HTML-panel behavior an API client can't use. For JSON, rescue it on the base controller:

```ruby
# app/controllers/avo/api/resources/v1/base_resources_controller.rb
rescue_from Avo::NotAuthorizedError do
  render json: { error: "Forbidden" }, status: :forbidden
end
```

Your Pundit setup is the **avo-authorization** skill; `config.current_user_method` itself is **avo-authentication**.

## Gotchas

Lead with the ones that fail silently or fail open:

- **No generated controller ⇒ no route ⇒ `404`.** Routes are drawn by globbing `app/controllers/avo/api/resources/*`. If `avo_api:generate` never ran, *nothing* is routed; if it ran before a resource existed, that resource alone is unreachable. "The API 404s everything" is almost always this, not the mount.
- **Authenticating is not the same as setting `current_user`.** `setup_authentication` does not touch `Avo::Current.user`. Verify a credential without resolving a user and every policy scope receives `nil` — which either raises `NoMethodError` (`user.admin?`) or, worse, silently returns everything. Override `current_user` in `BaseResourcesController`.
- **Assigning `Avo::Current.user` inside `setup_authentication` is silently discarded.** Avo's `init_app` runs after the hook and overwrites it from `config.current_user_method`. Go through `current_user`.
- **Policy scoping fails *open*.** Miss the `avo-authorization` add-on, the license feature, `config.authorization_client = :pundit`, or a resolved user, and the query simply isn't scoped — every record is returned with no error. Check all four before calling an endpoint restricted.
- **A denied policy *method* returns `302`, not `403`.** `Avo::NotAuthorizedError` is handled with a flash and a redirect to your root URL — an API client gets an HTML redirect. Restrict with policy **scopes**, and `rescue_from Avo::NotAuthorizedError` on the base controller if you need JSON.
- **Mount `mount_avo_api` OUTSIDE / before any `authenticate :user do … end` block.** Inside it, the API inherits your web-session guard and external access breaks. This doesn't make the API unauthenticated — it authenticates itself via `setup_authentication`.
- **There is no built-in token store, permission matrix, or token pepper.** Earlier drafts of the docs described `avo_api:install`, `avo_api_tokens`, permission grants, and `manage_tokens_if`. **None of them shipped** — there's no install generator and no migration. If you find that DSL in an app or a plan, it's wrong.
- **`skip_before_action :setup_authentication` leaves a `nil` user.** A public endpoint still runs its policy scopes, so any scope calling a method on `user` raises and the request 500s. Guard for `nil` first.
- **`avo_api:controllers` does not create `BaseResourcesController`.** It generates controllers that inherit a class that doesn't exist yet. Run `avo_api:generate`.
- **`per_page` is remembered in a cookie.** Avo stores it so the admin panel remembers the reader's choice; a client that keeps cookies carries its last `per_page` even when it omits the param. Send it explicitly if you need a fixed page size.
- **File URLs are permanent and unsigned.** `file`/`files` serialize the standard attachment URL — not signed, not expiring. Anyone who obtains one can fetch the file.
- **A `404` can mean the license is missing.** The controller checks the `avo-api` feature on the license and renders `{"error": "Not Found"}` when it isn't enabled — indistinguishable from a bad path. Check the license before debugging routes.
- **Verify before writing.** The gem is young and its docs were recently corrected; check the app's installed `avo-api` source rather than trusting memory.

## Report

When done, tell the user:

- **Files touched** (full paths): `Gemfile`, `config/routes.rb`, and every controller under `app/controllers/avo/api/resources/v1/` — plus the generator command(s) run.
- **The mount** shape and resulting base URL (`/api`, a custom path, or a subdomain), and an explicit confirmation it sits **outside** any `authenticate` block.
- **That the generator is load-bearing:** routes exist only for generated controllers, so every new resource needs `rails generate avo_api:controller <Name>` or it won't be reachable.
- **Which authentication scheme** you implemented in `setup_authentication`, and — separately — **how `current_user` is resolved**, since that's what the policies receive.
- **How access is restricted:** which Pundit scopes apply, that a denied policy *method* redirects rather than returning JSON, and that scoping silently fails open if the `avo-authorization` add-on, license feature, `authorization_client`, or user is missing.
- **Prerequisites still owed by the user:** the `avohq.io/addons/api` license (paid add-on — a missing feature flag renders as `404`) and the gem-server token to bundle (**avo-setup**).
- Any **controller overrides** you added (auth, CSRF, serialization, `rescue_from`) and the fields/views that shape the response.
