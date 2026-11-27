# Filtering by media type

Verified against live responses on 2026-11-27. Endpoint signatures are in [endpoints](endpoints.md); cost and access are in [providers](providers.md).

## Prefer a type-specific endpoint

| Keep only | Endpoint |
| --- | --- |
| Instagram reels | `instagram_v3_get_recommended_reels`, `instagram_v2_search_reels(keyword)`, `instagram_v2_fetch_user_reels`, `instagram_v3_get_user_reels` |
| TikTok photo/carousels | `tiktok_web_fetch_search_photo(keyword)` |
| TikTok video | `tiktok_app_v3_fetch_video_search_result(keyword, …)`, `tiktok_web_fetch_search_video(keyword, …)` |
| YouTube shorts | `youtube_web_v2_get_shorts_search_v2`, `youtube_web_v2_get_channel_shorts` |
| X image / video | No media-type argument in the schema; try query operators (`filter:images`, `filter:videos`) in `keyword` and verify the result before trusting it. |
| LinkedIn carousels | No dedicated endpoint; `type` on `get_user_posts` has undocumented values. |

## Post-filter fields (verified)

**Instagram** — in a mixed feed, use `media_type`:

| Value | Type | Corroborating fields |
| --- | --- | --- |
| `1` | single image | `product_type: "feed"` |
| `2` | video / reel | `product_type: "clips"`, `clips_metadata` present |
| `8` | carousel | `product_type: "carousel_container"`, `carousel_media_count` |

Observed on `instagram_v2_fetch_hashtag_posts(keyword="coverletter", feed_type="top")`: 10 items split 4 reels, 4 images, 2 carousels. The response nests posts at `$.data.data.items` (inside the JSON string in the MCP `result` field).

**TikTok** — `imagePost: true` (web) or `image_post_info` present (app v3), with `contents.length > 0`, means a photo carousel; a `video` object means a video. The two search endpoints already separate these. In app v3 search, items are at `$.data.search_item_list[].aweme_info`; in web photo search, at `$.data.item_list`.

**Reddit** — `filter_posts: string[]` exists on popular/home/subreddit feeds but the schema gives no enum and no description. Probe one call before claiming a type filter works.

**LinkedIn / X** — no verified post-type field in the schemas. Do not infer a type from a caption or a URL alone.

## Rules

- Verify output fields on one small live call; the `tools` schema documents inputs only.
- Keep the raw endpoint, `media_type`/type flag and query in any saved record so the filter can be reproduced.
- An empty result after filtering may mean a wrong type value, not that no such posts exist.
