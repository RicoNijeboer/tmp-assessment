# API

All endpoints live under `/api/v1` and require a bearer token, except login.
Successful responses wrap their payload in `data`. Send
`Accept: application/json` on every request.

Locally the API runs on `http://localhost:8100/api` (see the README).

## POST /api/v1/auth/login

Request body: `email`, `password`. Response 200:

    { "data": { "token": "1|abc..." } }

Send the token as `Authorization: Bearer <token>` on every other request.

Wrong credentials are a 422 with the message on `email`.

## GET /api/v1/devices

The authenticated user's devices, in the order they were added.

    {
      "data": [
        {
          "id": 1,
          "name": "Thuisbatterij",
          "type": "battery",
          "online": true,
          "installed_at": "2026-10-12T08:30:00Z"
        }
      ]
    }

- `type` is one of `battery`, `ev_charger` or `heat_pump`.
- `installed_at` is in UTC (ISO 8601).
- An empty list means the user has no devices yet.

## GET /api/v1/devices/{id}/readings

Energy consumed by one device per hour, for one calendar day.

Query parameters:

- `date` (required): the day as `YYYY-MM-DD`, in the `Europe/Amsterdam`
  time zone. Must not be in the future.

Response 200 for `date=2026-12-01`:

    {
      "data": [
        { "hour_start": "2026-11-30T23:00:00Z", "energy": 412 },
        { "hour_start": "2026-12-01T00:00:00Z", "energy": null },
        { "hour_start": "2026-12-01T01:00:00Z", "energy": 0 }
      ]
    }

- `hour_start` is the start of the hour in UTC (ISO 8601).
- `energy` is the energy consumed in that hour, in watt-hours (Wh), as an integer.
- `energy` is `null` when the device was offline and nothing was measured.
  `0` means the device was online and consumed nothing.
- A day has 24 entries, except when daylight saving time changes:
  23 on the last Sunday of March, 25 on the last Sunday of October.
- For today, only hours that have ended are returned.
- A day before the device was installed returns an empty list.

Errors:

| Status | When |
| --- | --- |
| 401 | Missing or invalid token |
| 404 | The device does not exist or belongs to another user |
| 422 | `date` is missing, malformed or in the future |

## PATCH /api/v1/devices/{id}

Gives one of the user's devices a name of their own.

Request body:

- `name` (required): the new name, at most 40 characters. Spaces at the start
  and the end are removed and do not count.

Response 200: the device as it is now, in the same shape as in
`GET /api/v1/devices`.

    {
      "data": {
        "id": 1,
        "name": "Batterij schuur",
        "type": "battery",
        "online": true,
        "installed_at": "2026-10-12T08:30:00Z"
      }
    }

Only `name` can be changed; any other field in the body is ignored.

Errors:

| Status | When |
| --- | --- |
| 401 | Missing or invalid token |
| 404 | The device does not exist or belongs to another user |
| 422 | `name` is missing, empty, not a string or longer than 40 characters |

## Errors in general

Every error has a `message`. A 422 also has `errors`, with the messages per
field, in Laravel's standard shape:

    {
      "message": "The date field is required.",
      "errors": { "date": ["The date field is required."] }
    }
