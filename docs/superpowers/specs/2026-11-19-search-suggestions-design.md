# Search suggestions as you type (2026-11-19)

Owner asked for search-as-you-type. Research: Mobbin flows (Pinterest, Google Photos, timespent,
Cosmos, Etsy) and search UX guides (Algolia, Setproduct, UX Magazine). On phones, the best apps show a
**suggestion list that updates on every letter** and show **photos on submit**. A live photo grid
under the keyboard is mostly hidden by the keyboard and costs a full image reload per pause.
Owner approved the suggestion list.

## Behaviour

- Empty field: page unchanged ("Try" chips + "Browse" category tiles).
- Typing: the chips and tiles are replaced, on every keystroke with no debounce, by:
  1. `Search for "<text>"` (submits the typed text).
  2. Up to 6 suggestions, each with a small photo, the label (typed part plain, the rest bold, as on
     Pinterest) and a detail line:
     - **word** (photo tag or style, e.g. "mountains"): "101 photos". Tap: search that word (same as
       a Try chip).
     - **collection** (e.g. "Mountain Lakes"): "Collection". Tap: opens the collection.
     - **category** (e.g. "Nature"): "Category". Tap: opens the category.
- Keyboard Search key: unchanged (submits the typed text).

## Matching (pure Kotlin, `SearchSuggestionIndex`)

- Vocabulary built once per catalog: tag + style terms from the search metadata (hyphens → spaces,
  lowercase, photo count, cover photo = first photo with that term). Terms on more than half the
  catalog are dropped ("photography" is on every photo). Collection and category names and covers.
- Tiers: label starts with the query → a word in the label starts with the query → label contains
  the query (3+ letters) → one-letter typo of a word's start (4+ letters, Levenshtein ≤ 1).
- Inside a tier: words (most photos first), then collections, then categories. At most 4 words, so
  collections still show. Duplicate labels keep the category, then the collection, over the word.
- A few hundred entries, so a lookup takes well under a millisecond and runs on every keystroke.

## Wiring

- `SearchInputViewState.Data.suggester` is built in `SearchInputViewModel` from
  `searchContentRepository.allSearchRemixMetadata`, `contentRepository.collectionStates` and
  `contentRepository.categoriesContent`. Swift calls `suggester.suggest(query)` from `onChange(of: text)`.
- Suggestions never touch `SearchSessionManager.searchQuery`, so typing never starts the full search.

## Not in scope

Photo grid as you type, recent searches, search analytics.
