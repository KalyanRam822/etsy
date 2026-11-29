# Craftify Handmade Marketplace

This ZIP keeps the original Stitch HTML design screens and adds a connected, responsive application entry point at `index.html`.

## Included
- `index.html` — working marketplace app and main entry point
- `supabase_schema.sql` — database tables, indexes, signup profile trigger and Row Level Security policies
- `supabase-config.js.example` — safe browser configuration template
- Original six design screens and their screenshots are retained in their folders

## Supabase setup
1. Open your Supabase project: `https://supabase.com/dashboard/project/ypqawwyjyhatwfyybzis` (use the project URL shown in your dashboard).
2. Open **SQL Editor → New query**, paste all of `supabase_schema.sql`, and click **Run**.
3. Open **Project Settings → API Keys** (or **Connect**). Copy the **Project URL** and the **publishable key** (`sb_publishable_...`).
4. Copy `supabase-config.js.example` to a new file named `supabase-config.js` beside `index.html`.
5. Put the Project URL and publishable key in `supabase-config.js`. Never use a `sb_secret_...` key or legacy `service_role` key in browser code. If a secret key was exposed in a screenshot/chat, rotate it in Supabase.
6. In **Authentication → URL Configuration**, set your local development URL as a redirect URL (for example `http://localhost:5500/**`) and set the Site URL to the URL you actually use.
7. Serve the folder using a local static server (for example VS Code Live Server) and open `index.html` through that server. Do not rely on `file://` for Auth redirects.

## What works
- Marketplace home, product catalogue search/category filter/sort, product detail
- Add/remove/update cart quantities (cart persists in this browser's local storage)
- Wishlist (persists in this browser's local storage)
- Supabase email/password sign-up and sign-in, sign-out, session restore
- User profile read/update and order history
- Seller product publishing to Supabase
- Order record and order-line creation for signed-in users
- RLS policies in the supplied SQL script

## Important limitations
- This is a marketplace starter, not a production Etsy clone. No payment gateway is connected; checkout records a pending order and does not charge a card. Do not enter real payment details.
- Shipping labels, tax calculation, email notifications, seller payouts, image uploads/storage, chat, and refund workflows are not implemented.
- The cart and wishlist are browser-local and are not synchronized across devices/accounts yet.
- The order total is calculated by the browser in this starter. Before accepting real orders, implement server-side price/stock validation (for example with a Supabase Edge Function) and connect a payment provider.
- Demo products are shown if the database has no active product rows. To test real checkout, first create products from the signed-in seller form so they have real database UUIDs.

## Security
The browser may contain only the Supabase project URL and publishable key. RLS is enabled for all application tables. Never expose a Supabase secret/service-role key in HTML, JavaScript, screenshots, GitHub, or any public client.
