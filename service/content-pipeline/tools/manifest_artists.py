"""Recover a manifest's artists from a published content-1a. Shared by both staging tools.

A catalog can credit more than one artist (e.g. NASA and each named NASA photographer). Rebuilding a
manifest from only the first artist re-credits every other artist's wallpapers to the main one, and the
publisher accepts that without a warning. So every artist, its collection label, and each wallpaper's
artistId have to come back out of the catalog.

Inverse of CatalogBuilder.kt:
- content["artists"] is the main artist first, then the manifest's `artists`, in order;
- an artist has a "<id>~featured" category labelled with its `collectionLabel`, or none if that was null;
- every wallpaper's artistId names its artist (the main one included).
"""
from typing import Callable

DEFAULT_COLLECTION_LABEL = "Featured"  # ManifestArtist.collectionLabel's default


def _collection_label(content: dict, artist_id: str):
    labels = [c["label"] for c in content["categories"] if c["id"] == f"{artist_id}~featured"]
    return labels[0] if labels else None


def artists_from(content: dict, path_for: Callable[[str], str]) -> tuple[dict, list[dict]]:
    """(main artist, further artists) as manifest entries. `path_for(seed)` resolves a media path."""
    out = []
    for a in content["artists"]:
        out.append({
            "id": a["id"],
            "label": a["label"],
            "profileImagePath": path_for(f"{a['id']}:profile"),
            "collectionLabel": _collection_label(content, a["id"]),
        })
    main, extra = out[0], out[1:]
    # Old single-artist manifests leave the main label at its default; keep writing them the same way.
    if main["collectionLabel"] == DEFAULT_COLLECTION_LABEL:
        del main["collectionLabel"]
    return main, extra


def credit(wallpaper: dict, main_id: str) -> dict:
    """The manifest's `artistId` field for a published wallpaper: absent when it is the main artist's."""
    return {} if wallpaper["artistId"] == main_id else {"artistId": wallpaper["artistId"]}
