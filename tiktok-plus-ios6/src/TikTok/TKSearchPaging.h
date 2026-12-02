#ifndef TK_SEARCH_PAGING_H
#define TK_SEARCH_PAGING_H

#include <stdbool.h>

/* A filtered/empty search page may still advance TikTok's cursor. */
static inline bool TKSearchHasNextPage(bool serverHasMore, long long previous,
                                       long long cursor)
{
    return serverHasMore && cursor > previous;
}

typedef enum {
    TKSearchDeliverPage,
    TKSearchContinuePage,
    TKSearchTryVideos
} TKSearchPageAction;

/* Bound automatic requests, but still try the video endpoint when general
 * search returns only creators/empty pages. Never restart an existing grid. */
static inline TKSearchPageAction TKSearchAction(bool videosOnly, bool hasResults,
    bool pageHasVideos, bool hasNextPage, unsigned remainingEmptyPages,
    bool failed, bool recoverableError)
{
    if (!failed && !pageHasVideos && hasNextPage && remainingEmptyPages)
        return TKSearchContinuePage;
    if (!videosOnly && !hasResults &&
        ((!failed && !pageHasVideos) || (failed && recoverableError)))
        return TKSearchTryVideos;
    return TKSearchDeliverPage;
}

#endif
