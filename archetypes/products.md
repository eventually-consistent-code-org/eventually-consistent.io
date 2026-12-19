+++
title = "{{ replace .File.ContentBaseName "-" " " | title }}"
date = {{ .Date }}
tags = []
summary = ""        # one sentence: the card, the search result and the meta description

# Product record. This frontmatter is the only place these facts live.
# A new product starts private and draft, on purpose. To publish it, set
# visibility = "public" and draft = false, both. The build stops on a page
# that is not public and not a draft.
product_id = "{{ .File.ContentBaseName }}"   # stable; never changes, even if the name does
visibility = "private"
draft = true
status = "in-development"   # available, preview, in-development, archived (data/vocab.toml)
category = ""               # optional; a key in data/vocab.toml
sort_order = 100            # where it sits in the catalog, low numbers first
# headline = ""             # optional; one line about the outcome
# logo = "img/products/{{ .File.ContentBaseName }}.png"   # optional; a file under assets/
# featured = true           # at most one product, the home page flagship
# repo = ""                 # only when the repository is public
# docs = ""                 # optional; documentation address

# Required once status is available or preview: how a visitor gets it.
# [primary_action]
# label = "View source"
# url = "https://..."
+++
