# Ruby Bundler — Basic DSpace 7 REST API Authentication Client

A Ruby command-line tool to authenticate against a **DSpace 7 REST API**, retrieve a JWT session token, and verify the session. Useful as a starting point for building scripts or tools that interact with a DSpace 7 repository using the Ruby programming language.
## Requirements

- Ruby 3.0+
- [Bundler](https://bundler.io/) (`gem install bundler`)

## Installation

```bash
git clone https://github.com/JamesEvansGit/ruby-dspace7-rest-auth.git
cd ruby-dspace7-rest-auth
bundle install
```

## Usage

```bash
bundle exec ruby dspace_auth.rb
```

You will be prompted for three values:

| Prompt | Example |
|---|---|
| Repository domain | `demo.dspace.org` or `https://my.repo.org` |
| Username | `admin@example.org` |
| Password | *(hidden input)* |

### Example session

```
DSpace 7 REST API Authentication
-----------------------------------
Repository domain (e.g. demo.dspace.org): demo.dspace.org
Username: admin@example.org
Password:

Connecting to https://demo.dspace.org/server ...

Authentication successful
==================================================
JWT Token:
  eyJhbGciOiJIUzI1NiJ9...

Session status:
  Authenticated : true
  Email         : admin@example.org
  Name          : Jane Smith

To use this token in subsequent requests, add the header:
  Authorization: Bearer eyJhbGciOiJIUzI1NiJ9...
```

## How it works

DSpace 7 uses JWT-based authentication over its REST API. The script follows the required handshake:

1. **CSRF token** — `GET /server/api/authn/status` to obtain the `DSPACE-XSRF-TOKEN` response header, required before any state-changing request.
2. **Login** — `POST /server/api/authn/login` with credentials and the CSRF token in the `X-XSRF-TOKEN` header. The server returns a JWT in the `Authorization: Bearer …` response header.
3. **Verify** — `GET /server/api/authn/status` with the JWT to confirm the session is active and retrieve account details.

A **10-second delay** is enforced between consecutive API calls to avoid overwhelming the server.

## Using the token

Copy the printed token and include it as a bearer token in any subsequent REST API request:

```bash
curl -H "Authorization: Bearer <token>" \
     https://your.dspace.org/server/api/core/collections
```

## Dependencies

| Gem | Purpose |
|---|---|
| [httparty](https://github.com/jnunemaker/httparty) | HTTP client |

## License

MIT
