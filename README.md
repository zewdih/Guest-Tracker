# Tap In — Afro House Guest Tracker

A small, privacy-first guest tracker for the house, built with React and Supabase and hosted on Netlify.

Live site: https://tap-in-afro-house.netlify.app/

## What it does

There are two separate kinds of guest stay:

- **Door form** (`/add`): a guest staying in the host's own room. No login.
- **Guest room calendar** (`/calendar`): booking the shared guest room. No login. Only these stays have the cleanup agreement and cleaning log.

| Page | Who it's for | What it does |
|---|---|---|
| `/` | Everyone | Home screen with links to everything below |
| `/add` | Hosts | Sign in a guest at the door |
| `/calendar` | Hosts | Book or cancel the guest room |
| `/clean` | Hosts | Log a guest room cleaning with a photo |
| `/feed` | Everyone | Lobby board: guest counts, host names and guest room status |
| `/login` | House President / House Manager | Sign in with email and password |
| `/manager` | House Manager | Guest registry, emergency roster, monthly stats, bookings, cleaning approvals and history |

## Everyday use

**Hosting a guest in your room?** Scan the door QR code (or visit `/add`), pick your name, enter your guest, check the review screen and complete the check-in.

**Booking the guest room?**
1. Pick your dates. Booking needs at least a day's notice; a signed-in House Manager can book same-day.
2. Fill in your details and agree to the cleanup checklist.
3. Clean the room within 48 hours of your guest leaving, or before the next booking, whichever comes first.
4. Log the cleaning at `/clean` using your booking email.
5. The House Manager approves it, or sends it back to be redone. The app doesn't send a notification, so the House Manager tells you.

**Stay statuses** are counted automatically:
- **Casual:** under 5 nights this month
- **Extended:** 5 or more nights this month (short visits add up)
- **Overstay:** a single visit of more than 7 nights (the reference fine is $43 a night to the host; the app only flags it)

## Privacy

- Guest names and phone numbers are protected by database rules, not just hidden on screen.
- The lobby board shows counts and host names only.
- Cancelling a booking or logging a cleaning uses your booking email, and shows the guest name on your own bookings.
- By council decision, **approved** cleaning photos and the host's name are public on the lobby board. Pending, sent-back and overdue cleanings are visible only to managers.

To check the lobby board yourself: open `/feed`, open your browser's **Network** tab, reload, and read the `lobby_feed` response. It has host names and dates, with no guest names or numbers.

## Settings

All in `src/config.js`:

| Setting | What it does |
|---|---|
| `GUEST_ROOM_PAUSED` | `true` closes guest room booking and the cleaning log to members. A signed-in House Manager can still use both, and members can still cancel. |
| `SHOW_HOST_NAMES` | `false` shows counts only on the "Who's around" list |
| `MANAGER_EMAIL` | The House Manager's email |
| `CLEANUP_STEPS` | The cleanup checklist hosts agree to |
| `OVERSTAY_FINE_PER_NIGHT` | Display reference only |
| `LIST_PREVIEW_COUNT` | Rows shown on manager lists before "Show all" |
| `DASHBOARD_REFRESH_INTERVAL` | How often the manager dashboard refreshes |

A changed setting reaches the live site after it's pushed to `main`.

## Run it on your computer

```bash
npm install
cp .env.example .env.local   # then paste in your Supabase URL and anon key
npm run dev                  # http://localhost:5173
```

To try it on a phone on the same Wi-Fi, run `npm run dev -- --host` and open the "Network" address it prints.

Use a separate development Supabase project in `.env.local` so testing never touches real data.

## Set up from scratch

You need free [Supabase](https://supabase.com) and [Netlify](https://netlify.com) accounts.

1. **Create a Supabase project** and save the database password.
2. **Build the database** from the migrations:
   ```bash
   npx supabase login
   npx supabase link --project-ref YOUR_PROJECT_REF
   npx supabase db push
   ```
3. **Add your keys.** Copy the Project URL and anon key from **Project Settings → API** into `.env`. The anon key is meant to be public. The service role key is only for backup scripts: never put it in frontend code or share it.
4. **Create the manager account.** In Supabase, go to **Authentication → Users → Add user** and set an email and password. Sign in once at `/login`, then change that row's `role` to `manager` in **Table Editor → profiles**.
5. **Add house members.** Add a row in `profiles` with a `display_name` for each person. They don't need accounts. To remove someone, set `active` to `false` instead of deleting them, so their visit history is kept.
6. **Deploy.** Connect the GitHub repo to Netlify and add `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` under **Site configuration → Environment variables**. Pushing to `main` deploys.
7. **Make the door QR code** pointing to `your-site.netlify.app/add` and post it by the front door.

## Tests and backups

| Command | What it does |
|---|---|
| `npm test` | Frontend tests |
| `npm run test:db` | Database tests (needs Docker and `npx supabase start`) |
| `npm run build` | Production build |
| `npm run backup` | Save the production tables to `backups/` |
| `npm run restore` | Restore tables from a backup |

Backups don't include the cleaning photos. Run a backup before any database change.

## Troubleshooting

**The "Who's hosting?" list is empty, or nothing loads.** Supabase pauses free projects after about a week without use. Open the Supabase dashboard, restore the project, wait a few minutes and reload.

## What this app does not do

- No payments or fine collection.
- No workshift or meal assignments.
- No notifications to hosts.

## License

Copyright (c) 2026 Zewditu Herring.

Dual-licensed under your choice of the [MIT License](LICENSE-MIT) or the [Apache License, Version 2.0](LICENSE-APACHE).
