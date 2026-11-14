# RLS test plan

**Must pass before merging `fix/rls`** into `phase2` or `redesign`. One run
covers RLS, storage, the sign-up trigger and the edge functions, including
`cancel-slot`.

Verifies that, once `supabase/rls_policies.sql` is applied, user B can't see
or change user A's data, through the app or through direct REST and storage
calls with the anon key. Run "before" step 2 first, to record that the hole
exists today.

Keys stay in environment variables in your terminal. Never paste them into a
chat, an issue or a commit.

## Setup

```sh
export URL=https://<project>.supabase.co
export ANON=<anon key>

# Access token for an email/password account.
tok() {
  curl -s "$URL/auth/v1/token?grant_type=password" \
    -H "apikey: $ANON" -H "Content-Type: application/json" \
    -d "{\"email\":\"$1\",\"password\":\"$2\"}" | jq -r .access_token
}
export A_JWT=$(tok a@test.com '<password A>')
export B_JWT=$(tok b@test.com '<password B>')

# REST helper: rest <path> <jwt> [extra curl args]
rest() { curl -s "$URL/rest/v1/$1" -H "apikey: $ANON" -H "Authorization: Bearer $2" "${@:3}"; }
```

Both accounts must be confirmed (email confirmation is on).

1. In the app, account **A**: make one wound check, save one comparison, set a
   profile photo and book one appointment. Account **B**: make one check and
   book one appointment.
2. From the dashboard, note A's user id (`A_UID`), one of A's `image_url`
   values (`A_IMG`), A's appointment id (`A_APPT`) and B's appointment id
   (`B_APPT`).

## Before applying (records the problem)

| Check | Command | Today |
|---|---|---|
| B reads A's checks | `rest "wounds?select=user_id,image_url" $B_JWT` | A's rows are listed too |
| Anon reads everything | `rest "users?select=user_id" $ANON` | rows are returned |

## After applying

| # | Check | Command | Expected |
|---|---|---|---|
| 1 | Anon reads nothing | `rest "wounds?select=*" $ANON` (repeat for `users`, `wound_comparisons`, `appointments`) | `[]` |
| 2 | B sees only B | `rest "wounds?select=user_id" $B_JWT` | only B's id |
| 3 | B can't target A | `rest "users?user_id=eq.$A_UID" $B_JWT` | `[]` |
| 4 | B can't write as A | `rest wounds $B_JWT -X POST -H "Content-Type: application/json" -d "{\"user_id\":\"$A_UID\",\"image_url\":\"x\"}"` | 403, "new row violates row-level security policy" |
| 5 | B can't cancel A's appointment | `rest "appointments?id=eq.$A_APPT" $B_JWT -X PATCH -H "Prefer: return=representation" -H "Content-Type: application/json" -d '{"status":"cancelled"}'` | `[]` (0 rows); A's appointment unchanged |
| 6 | B can't reschedule their own | `rest "appointments?id=eq.$B_APPT" $B_JWT -X PATCH -H "Content-Type: application/json" -d '{"date":"2030-01-01"}'` | 401/403 permission denied (only `status` is updatable) |
| 7 | B can cancel their own | same as 5 with `$B_APPT` | 1 row, status `cancelled` |
| 8 | B can't un-cancel | `rest "appointments?id=eq.$B_APPT" $B_JWT -X PATCH -H "Content-Type: application/json" -d '{"status":"confirmed"}'` | 403 (check fails) |
| 9 | B can't insert appointments | `rest appointments $B_JWT -X POST -H "Content-Type: application/json" -d "{\"user_id\":\"$A_UID\",\"date\":\"2030-01-01\",\"time\":\"09:00:00\"}"` | 403 |
| 10 | B can't sign A's files | `curl -s -X POST "$URL/storage/v1/object/sign/wound-images/$A_UID/original_wound/$A_IMG" -H "apikey: $ANON" -H "Authorization: Bearer $B_JWT" -H "Content-Type: application/json" -d '{"expiresIn":60}'` | 400, "Object not found" |
| 11 | B can't list A's folder | `curl -s -X POST "$URL/storage/v1/object/list/wound-images" -H "apikey: $ANON" -H "Authorization: Bearer $B_JWT" -H "Content-Type: application/json" -d "{\"prefix\":\"$A_UID/\"}"` | `[]` |
| 12 | No public file access | `curl -sI "$URL/storage/v1/object/public/wound-images/$A_UID/original_wound/$A_IMG"` | 400/404 |
| 13 | B can't upload into A's folder | `curl -s -X POST "$URL/storage/v1/object/wound-images/$A_UID/x.jpg" -H "apikey: $ANON" -H "Authorization: Bearer $B_JWT" -H "Content-Type: image/jpeg" --data-binary @some.jpg` | 403 |
| 14 | A still works | repeat 2 and 10 with `$A_JWT` and A's own data | A's rows; a signed URL |
| 15 | Profile pictures | repeat 10–13 with bucket `profile-picture` and path `$A_UID/profile_$A_UID.<ext>` | same as 10–13 |
| 16a | Profile photo bucket is private | `curl -sI "$URL/storage/v1/object/public/profile-picture/$A_UID/profile_$A_UID.<ext>"` | 400/404 (it was public before) |

## Sign-up trigger

| # | Check | Expected |
|---|---|---|
| 16 | Sign up a new account C in the app (full name "Test Person") | app says "Check your email…" and returns to Sign in; it does not enter the app |
| 17 | Dashboard: `public.users` row for C | exists, `name = 'Test Person'`, email set, created by the trigger |
| 18 | Sign up again with C's email | same message; no second `auth.users` or `public.users` row |
| 19 | Confirm C's email, sign in | app opens; Profile shows "Test Person" |

## Edge functions

**Warning:** before the `book-slot` fix, test 21 creates a real Google
Calendar event. Run it only against a test calendar, or delete the event
afterwards.

| # | Check | Command | Expected |
|---|---|---|---|
| 20 | No token | `curl -s -X POST "$URL/functions/v1/get-slots" -H "Content-Type: application/json" -d '{"date":"2030-01-07"}'` | 401 from the gateway (Verify JWT on) |
| 21 | Anon key only | `curl -s -X POST "$URL/functions/v1/book-slot" -H "Authorization: Bearer $ANON" -H "Content-Type: application/json" -d "{\"date\":\"2030-01-07\",\"time\":\"09:00\",\"patientName\":\"x\",\"phone\":\"0\",\"userId\":\"$A_UID\"}"` | 401 "Not signed in"; no calendar event, no row |
| 22 | Anon key only, slots | same as 20 with `-H "Authorization: Bearer $ANON"` | 401 "Not signed in" |
| 23 | B books "as A" | as 21 with `$B_JWT` | 200; the new appointment row has **B's** `user_id` (body `userId` ignored) |
| 24 | Error body | `get-slots` with `$B_JWT` and no date | 400 `{"error": "..."}`, no `debugInfo` |

## cancel-slot

Use appointments booked in the app for this test (they create real Google
Calendar events). `A_APPT2` is a new confirmed appointment of A's, and
`B_APPT2` one of B's. Check the clinic calendar after each step.

```sh
cancel() { curl -s -w "\nHTTP %{http_code}\n" -X POST "$URL/functions/v1/cancel-slot" \
  -H "Authorization: Bearer $2" -H "Content-Type: application/json" \
  -d "{\"appointmentId\":\"$1\"}"; }
```

| # | Check | Command | Expected |
|---|---|---|---|
| 25 | Anon key only | `cancel $A_APPT2 $ANON` | 401 "Not signed in"; nothing changes |
| 26 | B cancels A's appointment | `cancel $A_APPT2 $B_JWT` | 404 "Appointment not found"; A's row and calendar event unchanged |
| 27 | A cancels their own | `cancel $A_APPT2 $A_JWT` | 200, `"status":"cancelled"`; the event is gone from the clinic calendar |
| 28 | Cancel again | `cancel $A_APPT2 $A_JWT` | 200, same row; no error |
| 29 | Missing id | `cancel "" $A_JWT` | 400 "Missing appointmentId" |
| 30 | Slot free again | in the app, book the slot A just cancelled | slot is offered and books |
| 31 | In the app | B cancels `B_APPT2` from the appointment card | it moves to History as cancelled; the event is gone |
| 32 | After part D (no direct cancelling) | `rest "appointments?id=eq.$B_APPT" $B_JWT -X PATCH -H "Content-Type: application/json" -d '{"status":"cancelled"}'` | 401/403 permission denied: cancelling only works through `cancel-slot` |
| 33 | After part D, in the app | book, then cancel from the appointment card and from the details screen | both succeed; the appointment moves to History as cancelled at once (no restart); its calendar event is gone |

## App regression run (simulator, A then B)

- Sign in, sign out, sign in as the other account: nothing of the first account shows.
- Profile: loads, edit name, change photo, photo shows after restart.
- New wound check: upload, results images, history images.
- Comparison: save, history shows the overlay.
- Appointments: slots load, book, the booking appears, cancel.
- Realtime: no table is in the realtime publication (preflight 0g), so lists
  don't update live today either. A new check shows after the screen reloads
  its data (e.g. restart). Compare with the same steps before applying RLS.
- Sign up (see 16–19).

## If something breaks

Run section 6 (rollback) of `rls_policies.sql`. Disabling RLS restores
today's behaviour immediately. Then note the failing screen and request
(status code and message).
