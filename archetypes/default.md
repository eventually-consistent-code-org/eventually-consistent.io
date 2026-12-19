+++
title = "{{ replace .File.ContentBaseName "-" " " | title }}"
date = {{ .Date }}
draft = true
tags = []
summary = ""        # also used as the meta description — write one
# Optional, all of it. Leave a line out and nothing breaks (docs/publishing.md):
# category = "engineering"    # product-news, engineering, perspectives, building-in-public
# products = ["egad"]         # product ids; puts this post on those product pages
# excerpt = ""                # a shorter line for cards; falls back to summary
# featured = true             # second big card on the journal, never the first
# Optional per-post social-share image (overrides the site default):
# [cover]
#   image = "img/your-post-cover.png"
#   alt = "..."
+++
