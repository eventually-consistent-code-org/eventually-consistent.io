+++
title = "Optica"
date = 2026-12-16T00:00:00Z
lastmod = 2026-12-19T00:00:00Z
draft = false
tags = ["optica", "photography", "macos"]
summary = "A local-first photo catalog and non-destructive RAW editor for Apple Silicon Macs, picking up where Aperture 3 left off."
description = "Optica is a local-first photo catalog and non-destructive RAW editor for Apple Silicon Macs, in development. Three places (Library, Develop, Deliver), your originals under your control, and no cloud account needed."
repo = "https://github.com/eventually-consistent-code-org/Optica"

# Product record. This frontmatter is the only place these facts live.
product_id = "optica"
visibility = "public"
status = "in-development"
category = "photography"
headline = "The technology disappears, so you can concentrate on the photograph."
sort_order = 50
logo = "img/products/optica.png"

[primary_action]
label = "View source"
url = "https://github.com/eventually-consistent-code-org/Optica"
+++

Remember Aperture? If you shot seriously on a Mac back when it was around you
probably do, and you probably still miss it. Projects, albums, stacks, versions,
a light table you could actually think on... and then Apple stopped developing
it, and a lot of us ended up renting our own photo library back from somebody
else's cloud. Optica is my answer to that. It picks up where Aperture 3 left
off, built for the Macs we have now.

## What is Optica?

Optica is a photo catalog and a non-destructive RAW editor for Apple Silicon
Macs, and it's local-first. That last part is the whole point, so here's what
it means in plain terms:

- **Your library lives on your Mac.** Your originals, your metadata, your
  backups and your exports stay under your control.
- **No cloud account is needed** for the basics. You open the app and you work.
- **Your originals are left alone.** Editing is non-destructive, so an
  adjustment is a set of instructions the catalog keeps, never a change to
  the file your camera wrote.

The catalog borrows the ideas that made Aperture a pleasure to organize in:
projects, albums, stacks and versions, with a light table for laying a shoot
out and looking at it.

## Three places, and only three

Most photo apps grow a new tab for every feature until you need a map to find
the crop tool. Optica has three places, and it's going to stay three:

| Place | What you do there |
| --- | --- |
| **Library** | Bring photos in, find them, sort them, organize them |
| **Develop** | Edit a photo |
| **Deliver** | Get photos out: export, print, publish a gallery |

Everything else shows up inside one of those three as a mode, an inspector or
a sheet, right where you'd need it. Why so strict? Because the job of the
software is to get out of the way. You came to look at a photograph, not to
operate an application.

## Why the catalog comes first

Here's the part that will look backwards if you're waiting on sliders... the
first thing Optica has to be good at is the boring thing. Importing from a
folder or a card, browsing a big library without the interface stalling, and
coming back in one piece from a crash, a folder you moved, or a drive that
isn't plugged in today.

Nothing built on top of a catalog can be trusted until the catalog can. A
beautiful RAW engine sitting on a library that loses an edit when the power
blinks is not a tool, it's a liability. So the catalog gets proven first, and
editing, export and print come after it. I'd rather ship that order late than
ship the other order at all.

## Where it is today

Optica is in development, and early. I'm not going to dress that up, so here
is exactly what exists:

- **The app opens into its three-place shell.** Sidebar, content and
  inspector, a Library / Develop / Deliver chooser in the toolbar, a real
  menu bar, and Command-1, 2 and 3 to move between them.
- **Those three places are empty.** There is no import, no editing and no
  export yet.
- **It's a sandboxed Mac app**, written in Swift, with every service in its
  own module so the parts that touch your photos never depend on the parts
  that draw the window.
- **Color, type and spacing are defined once**, and a test holds every text
  and control color to WCAG 2.2 contrast in light, dark and Increase Contrast.
- **You can drive the shell from the keyboard alone**, and Apple's own
  accessibility audit passes on all three places in dark appearance, with
  one group the system draws let through and the reason written down.
  VoiceOver hasn't been run against it yet, so I'm not claiming that one.
- **The catalog's groundwork is in.** It's built on SQLite, and the app checks
  at every launch that the full-text search and snapshot features it depends
  on are really there, before anything gets built on top of them.
- **The whole check runs on macOS 26**, the oldest macOS the app supports, so
  a pass there is a pass on the floor and not only on my machine.

That's a foundation and not much of a photo app... which is the right order,
for the reason in the section above.

## Where it's headed

So what goes in those empty places? Here's the design for Develop, the place
where you edit one photo. Nothing in this picture works yet... it's the target
the shell above is being built toward.

{{< mockup src="/img/mockups/optica.webp" alt="Optica's Develop place as designed: one photo of a temple under red maples fills the window, with a histogram and Light, Color, Detail, Geometry and Masks controls down the right side and a filmstrip along the bottom." width="1440" height="900" >}}
The Develop place: one photo, its adjustments beside it, the filmstrip under it. The photo is a stand-in.
{{< /mockup >}}

## What you'll need

- An Apple Silicon Mac
- macOS 26 or later

There's nothing to download yet. When there is, this page is where it'll be.

## What about AI?

It's in the plan, on one condition: it runs on your Mac. Your photographs are
yours, and help with culling or finding a shot is not worth shipping your
library off to someone's server to get it. Nothing of the kind is built yet,
so that's a promise about direction and not a feature list.

More to come...
