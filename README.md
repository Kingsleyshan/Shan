# King Social

A friendship/community web app. Messaging is restricted to accepted friend connections.

## Activate the live app
1. Create a Supabase project.
2. In Supabase, open SQL Editor, create a query, paste all of `supabase-schema.sql`, and run it.
3. In Project Settings → API (or Connect), copy the Project URL and the public anon/publishable key. Never use a service_role or secret key in a browser app.
4. Open https://king-social.onrender.com and paste those two public values into the setup panel.
5. Create an account. If email confirmation is enabled, confirm the email before signing in.

## Included
- Email/password authentication
- User profiles and image upload (JPG/PNG/WebP, 3 MB max)
- Discover profiles
- Friend requests and acceptance
- Realtime messaging between accepted friends
- Report submission and database-backed blocking table
- Row Level Security policies for core tables

## Important launch limitations
This is a starter implementation, not a fully moderated production social network. Reports are stored but no moderator dashboard or response workflow exists yet. The initial UI provides reporting but does not yet expose the block action. Public avatar images can be viewed by anyone with the image URL. Add a trusted moderation team, age-appropriate community rules, abuse handling, rate limits, email verification, backup/retention policies and security review before inviting the public. Do not collect precise location, school details, phone numbers or private images from users.
