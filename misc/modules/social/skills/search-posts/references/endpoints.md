# Popular-post endpoints

Tool names come from live `tikhub-mcp tools PLATFORM` schemas (free metadata). Types and caveats are in [type-filters](type-filters.md); access and cost are in [providers](providers.md).

## Where "popular" lives

| Platform | Endpoint | Notes |
| --- | --- | --- |
| Reddit | `reddit_app_fetch_popular_feed(language?, sort?, time?, filter_posts?, after?)` | The only endpoint literally named *popular*. `filter_posts: string[]` has no documented values — probe before relying on it. `reddit_app_fetch_subreddit_feed` and `reddit_app_fetch_home_feed` take the same undocumented param. |
| TikTok | `tiktok_ads_get_top_contents_list(period_end_timestamp, period_dimension?, country_code?, content_label_ids?, order_by_metric?, …)` | Popular-video leaderboard. Also `tiktok_web_fetch_explore_post`, `tiktok_web_fetch_home_feed`, `tiktok_app_v3_fetch_home_feed`, `tiktok_ads_get_trends_hashtag_list`. |
| Instagram | `instagram_v3_get_explore`, `instagram_v3_get_recommended_reels`, `instagram_fetch_explore_sections` → `instagram_fetch_section_posts`, `instagram_v2_fetch_hashtag_posts(keyword, feed_type?, …)` | Hashtag `feed_type` defaults to `"top"` — the closest thing to a popular-post keyword search. |
| X / Twitter | `twitter_web_fetch_search_timeline(keyword, search_type?, cursor?)` | `search_type` defaults to `"Top"` (a sort, not a media type). Also `twitter_web_fetch_trending(country?)`, `twitter_web_fetch_list_timeline(list_id, cursor?)`. |
| YouTube | `youtube_web_v2_get_general_search_v2(keyword?, …, type?, duration?, sort_by?)` and `youtube_web_v2_get_shorts_search_v2(...)` | `type` / `duration` filters exist; dedicated shorts endpoints. |
| LinkedIn | `linkedin_web_v2_get_user_posts(url, type?, …)`, `linkedin_web_v2_get_company_posts(url, …, sort_by?)` | No global popular search. `type` defaults to `"posts"`, values undocumented. |
| Threads | `threads_web_search_posts(query)` | No popular feed. |

## Filtered tool index (discovery / feed / type-specific)

- **instagram** `instagram_fetch_user_posts`, `instagram_fetch_user_posts_v2`, `instagram_fetch_user_reels`, `instagram_fetch_hashtag_posts`, `instagram_fetch_explore_sections`, `instagram_fetch_section_posts`
- **instagram** `instagram_v2_fetch_user_posts`, `instagram_v2_fetch_user_reels`, `instagram_v2_search_reels(keyword)`, `instagram_v2_search_hashtags(keyword)`, `instagram_v2_fetch_hashtag_posts(keyword, feed_type?, pagination_token?)`
- **instagram** `instagram_v3_get_user_posts`, `instagram_v3_get_user_reels`, `instagram_v3_get_recommended_reels(first?, after?)`, `instagram_v3_get_explore(max_id?)`, `instagram_v3_get_hashtag_posts(tag, max_id?)`, `instagram_v3_search_hashtags(query)`
- **linkedin** `linkedin_web_v2_get_user_posts(url, type?, start?, pagination_token?)`, `linkedin_web_v2_get_company_posts(url, start?, pagination_token?, sort_by?)`
- **reddit** `reddit_app_fetch_popular_feed`, `reddit_app_fetch_home_feed`, `reddit_app_fetch_subreddit_feed`, `reddit_app_fetch_explore_feed`, `reddit_app_fetch_topic_feed`, `reddit_app_fetch_trending_searches`, `reddit_app_fetch_user_posts`
- **threads** `threads_web_fetch_user_posts`, `threads_web_search_posts(query)`
- **tiktok** `tiktok_web_fetch_explore_post`, `tiktok_web_fetch_search_video`, `tiktok_web_fetch_search_photo(keyword, count?, …)`, `tiktok_web_fetch_home_feed`, `tiktok_app_v3_fetch_home_feed`
- **tiktok** `tiktok_app_v3_fetch_video_search_result(keyword, offset?, count?, sort_type?, publish_time?, region?)`, `tiktok_ads_get_trends_hashtag_list`, `tiktok_ads_get_top_contents_list`
- **twitter** `twitter_web_fetch_search_timeline(keyword, search_type?, cursor?)`, `twitter_web_fetch_trending`, `twitter_web_fetch_list_timeline`, `twitter_web_fetch_user_media`
- **youtube** `youtube_web_v2_get_general_search_v2`, `youtube_web_v2_get_shorts_search_v2`, `youtube_web_v2_get_channel_shorts`, `youtube_web_v2_get_channel_videos`, `youtube_web_get_channel_short_videos`

Re-run `tikhub-mcp tools PLATFORM` for current signatures; this index is a starting point, not a guarantee that a tool still exists.
