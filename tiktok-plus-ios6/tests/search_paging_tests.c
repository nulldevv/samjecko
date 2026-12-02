#include "../src/TikTok/TKSearchPaging.h"
#include <assert.h>
#include <stdio.h>

int main(void)
{
    /* A genuinely empty page still points at a later page of results. */
    assert(TKSearchHasNextPage(true, 0, 12));
    assert(TKSearchAction(false, false, false,
        TKSearchHasNextPage(true, 0, 12), 2, false, false) == TKSearchContinuePage);
    /* Creators-only first page, followed by an exhausted general search:
     * try the video route even though the cursor is no longer zero. */
    assert(TKSearchAction(false, false, false,
        TKSearchHasNextPage(true, 12, 24), 1, false, false) == TKSearchContinuePage);
    assert(TKSearchAction(false, false, false,
        TKSearchHasNextPage(false, 24, 24), 0, false, false) == TKSearchTryVideos);
    assert(TKSearchAction(true, false, true, false, 2, false, false) == TKSearchDeliverPage);
    /* The limit must be bounded even if every page promises more results. */
    bool videosOnly = false;
    unsigned remaining = 2, requests = 0, switches = 0;
    for (;;) {
        ++requests;
        TKSearchPageAction action = TKSearchAction(videosOnly, false, false, true, remaining, false, false);
        if (action == TKSearchContinuePage) { --remaining; continue; }
        if (action == TKSearchTryVideos) { videosOnly = true; remaining = 2; ++switches; continue; }
        break;
    }
    assert(requests == 6 && switches == 1);
    /* Bad/repeated cursors cannot cause an infinite page loop. */
    assert(!TKSearchHasNextPage(true, 24, 24));
    assert(!TKSearchHasNextPage(true, 24, 0));
    assert(!TKSearchHasNextPage(false, 0, 24));
    /* Never restart page zero after the grid has already displayed videos. */
    assert(TKSearchAction(false, true, false, false, 2, false, false) == TKSearchDeliverPage);
    assert(TKSearchAction(false, true, false, false, 2, true, true) == TKSearchDeliverPage);
    /* Transport failures remain visible; an API refusal may use the fallback once. */
    assert(TKSearchAction(false, false, false, false, 2, true, false) == TKSearchDeliverPage);
    assert(TKSearchAction(false, false, false, false, 2, true, true) == TKSearchTryVideos);
    assert(TKSearchAction(true, false, false, false, 2, true, true) == TKSearchDeliverPage);
    puts("search paging scenarios passed");
    return 0;
}
