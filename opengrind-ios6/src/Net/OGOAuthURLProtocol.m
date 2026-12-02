#import "OGOAuthURLProtocol.h"
#import "TNHTTPRequest.h"
#import "TNSettings.h"
#import "TNUtils.h"
#import "OGCommon.h"
#import "OGLegacyCollections.h"

static NSString * const kOGOAuthHandledKey = @"OGOAuthURLProtocolHandled";
static NSString * const kOGDesktopSafariUA = @"Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 Safari/605.1.15";
static NSString * const kOGGoogleClientID = @"1036042917246-htcnf9mm3qnis86l47ngp0a9ncqsll7j.apps.googleusercontent.com";

static OGOAuthProtocolMode g_oauthMode = OGOAuthProtocolModeNone;
static OGOAuthTokenCallback g_oauthCallback = nil;
static BOOL g_oauthRegistered = NO;

@interface OGOAuthURLProtocol ()
@property (nonatomic, strong) TNHTTPRequest *httpRequest;
@property (nonatomic) BOOL cancelled;
@end

@implementation OGOAuthURLProtocol

+ (void)beginSessionWithMode:(OGOAuthProtocolMode)mode callback:(OGOAuthTokenCallback)callback
{
    @synchronized (self) {
        g_oauthMode = mode;
        g_oauthCallback = [callback copy];
        if (!g_oauthRegistered) {
            [NSURLProtocol registerClass:self];
            g_oauthRegistered = YES;
        }
    }
}

+ (void)endSession
{
    @synchronized (self) {
        g_oauthMode = OGOAuthProtocolModeNone;
        g_oauthCallback = nil;
        if (g_oauthRegistered) {
            [NSURLProtocol unregisterClass:self];
            g_oauthRegistered = NO;
        }
    }
}

+ (BOOL)isSessionActive
{
    @synchronized (self) {
        return g_oauthMode != OGOAuthProtocolModeNone;
    }
}

+ (void)deliverToken:(NSString *)token error:(NSString *)errorMessage
{
    OGOAuthTokenCallback cb = nil;
    @synchronized (self) {
        cb = g_oauthCallback;
        g_oauthCallback = nil;
    }
    if (cb) {
        OGMain(^{ cb(token, errorMessage); });
    }
}

+ (NSString *)extractAccessTokenFromString:(NSString *)text
{
    if (!text.length) return nil;
    NSRange r = [text rangeOfString:@"access_token=" options:NSCaseInsensitiveSearch];
    if (r.location != NSNotFound) {
        NSString *tail = [text substringFromIndex:r.location + r.length];
        NSCharacterSet *stops = [NSCharacterSet characterSetWithCharactersInString:@"&#\"'\\ \t\r\n)}"];
        NSRange end = [tail rangeOfCharacterFromSet:stops];
        NSString *raw = end.location == NSNotFound ? tail : [tail substringToIndex:end.location];
        NSString *decoded = [raw stringByReplacingPercentEscapesUsingEncoding:NSUTF8StringEncoding] ?: raw;
        if (decoded.length > 10) return decoded;
    }
    NSRange rJson = [text rangeOfString:@"\"access_token\"" options:NSCaseInsensitiveSearch];
    if (rJson.location != NSNotFound) {
        NSString *tail = [text substringFromIndex:rJson.location + rJson.length];
        NSRange q1 = [tail rangeOfString:@"\""];
        if (q1.location != NSNotFound) {
            NSString *after = [tail substringFromIndex:q1.location + 1];
            NSRange q2 = [after rangeOfString:@"\""];
            if (q2.location != NSNotFound) {
                NSString *tok = [after substringToIndex:q2.location];
                if (tok.length > 10) return tok;
            }
        }
    }
    return nil;
}

+ (BOOL)canInitWithRequest:(NSURLRequest *)request
{
    if (![self isSessionActive]) return NO;
    if ([NSURLProtocol propertyForKey:kOGOAuthHandledKey inRequest:request]) return NO;
    NSString *scheme = [request.URL.scheme lowercaseString];
    if ([scheme isEqualToString:@"https"] || [scheme isEqualToString:@"http"] || [scheme isEqualToString:@"storagerelay"]) {
        return YES;
    }
    return NO;
}

+ (NSURLRequest *)canonicalRequestForRequest:(NSURLRequest *)request
{
    return request;
}

- (NSData *)googleHelperHTMLData
{
    NSString *oauthURL = [NSString stringWithFormat:
        @"https://accounts.google.com/o/oauth2/auth?client_id=%@&redirect_uri=storagerelay%%3A%%2F%%2Fhttps%%2Fweb.grindr.com%%3Fid%%3Dauth1&response_type=token&scope=email%%20profile&include_granted_scopes=true&prompt=select_account",
        kOGGoogleClientID];

    NSString *html = [NSString stringWithFormat:
        @"<!DOCTYPE html><html><head><meta charset='utf-8'/>"
        @"<meta name='viewport' content='width=device-width,initial-scale=1,maximum-scale=1'/>"
        @"<title>Sign In with Google</title>"
        @"<style>"
        @"body{margin:0;background:#121215;color:#f5f5f7;font-family:-apple-system,HelveticaNeue,sans-serif;display:flex;align-items:center;justify-content:center;min-height:100vh;padding:20px;box-sizing:border-box;text-align:center;}"
        @".card{background:#1d1d24;border:1px solid #353542;border-radius:14px;padding:24px;max-width:360px;width:100%%;box-shadow:0 8px 24px rgba(0,0,0,0.5);}"
        @"h2{margin:0 0 10px 0;font-size:19px;color:#ffb300;}"
        @"p{font-size:13px;line-height:1.45;color:#b8b8c4;margin:0 0 18px 0;}"
        @".btn{display:block;width:100%%;padding:13px 16px;border-radius:9px;border:none;font-size:15px;font-weight:bold;cursor:pointer;text-decoration:none;box-sizing:border-box;margin-bottom:10px;}"
        @".primary{background:#ffb300;color:#121215;}"
        @".secondary{background:#2c2c38;color:#f5f5f7;border:1px solid #444455;}"
        @"</style></head><body>"
        @"<div class='card'>"
        @"<h2>Google Sign-In</h2>"
        @"<p>Tap below to authorize your account. If this older WebView cannot complete Google's modern login page, use the <b>Wi-Fi / QR Handoff</b> tab instead.</p>"
        @"<a class='btn primary' href='%@'>Continue with Google</a>"
        @"<button class='btn secondary' type='button' onclick='startGis()'>Use GIS Popup Relay</button>"
        @"<p id='st' style='margin-top:10px;font-size:12px;color:#ff8a65;'></p>"
        @"</div>"
        @"<script>"
        @"function report(tok){ location.replace('https://web.grindr.com/__open_grind_oauth__?token=' + encodeURIComponent(tok)); }"
        @"window.opener = { closed:false, focus:function(){}, blur:function(){}, close:function(){}, postMessage:function(d){ var m = /access_token[\"\\x27\\s]*[=:][\"\\x27\\s]*([^\"\\x27&\\s\\\\)}]+)/i.exec(typeof d==='string'?d:JSON.stringify(d)); if(m&&m[1]) report(decodeURIComponent(m[1])); } };"
        @"window.addEventListener('message', function(ev){ var s = typeof ev.data==='string'?ev.data:JSON.stringify(ev.data); var m=/access_token[\"\\x27\\s]*[=:][\"\\x27\\s]*([^\"\\x27&\\s\\\\)}]+)/i.exec(s||''); if(m&&m[1]) report(decodeURIComponent(m[1])); }, true);"
        @"function startGis(){ var st=document.getElementById('st'); st.innerHTML='Loading Google Identity Services...'; var s=document.createElement('script'); s.src='https://accounts.google.com/gsi/client'; s.onload=function(){ try { var tc=google.accounts.oauth2.initTokenClient({client_id:'%@',scope:'email profile',callback:function(r){ if(r&&r.access_token) report(r.access_token); else st.innerHTML='No token returned'; }}); tc.requestAccessToken({prompt:'select_account'}); } catch(e){ st.innerHTML='GIS unsupported in this WebView ('+e+'). Use Continue or Wi-Fi Handoff.'; } }; s.onerror=function(){ st.innerHTML='Could not load GIS script.'; }; document.head.appendChild(s); }"
        @"</script></body></html>",
        oauthURL, kOGGoogleClientID];
    return [html dataUsingEncoding:NSUTF8StringEncoding];
}

- (NSData *)injectRelayScriptIfNeeded:(NSData *)body url:(NSURL *)url contentType:(NSString *)ct
{
    if (!body.length || !ct) return body;
    NSString *lowerCT = [ct lowercaseString];
    if ([lowerCT rangeOfString:@"text/html"].location == NSNotFound) return body;
    NSString *host = [url.host lowercaseString];
    if (![host isEqualToString:@"accounts.google.com"]) return body;

    NSString *html = [[NSString alloc] initWithData:body encoding:NSUTF8StringEncoding];
    if (!html) return body;

    // Check if the HTML itself already holds an access_token in an inline script
    NSString *inlineTok = [OGOAuthURLProtocol extractAccessTokenFromString:html];
    if (inlineTok.length && [html rangeOfString:@"storagerelay"].location != NSNotFound) {
        [OGOAuthURLProtocol deliverToken:inlineTok error:nil];
    }

    NSString *shim =
        @"<script>(function(){"
        @"function _ogSend(t){ try{ location.replace('https://web.grindr.com/__open_grind_oauth__?token='+encodeURIComponent(t)); }catch(e){} }"
        @"function _ogScan(d){ try{ var s=(typeof d==='string')?d:JSON.stringify(d); var m=/access_token[\"\\x27\\s]*[=:][\"\\x27\\s]*([^\"\\x27&\\s\\\\)}]+)/i.exec(s||''); if(m&&m[1]) _ogSend(decodeURIComponent(m[1])); }catch(e){} }"
        @"var stub={closed:false,focus:function(){},blur:function(){},close:function(){this.closed=true;},postMessage:function(d){_ogScan(d);}};"
        @"try{window.opener=stub;}catch(e){}"
        @"try{window.addEventListener('message',function(ev){_ogScan(ev.data);},true);}catch(e){}"
        @"})();</script>";

    NSRange head = [html rangeOfString:@"<head>" options:NSCaseInsensitiveSearch];
    if (head.location != NSNotFound) {
        NSMutableString *m = [html mutableCopy];
        [m insertString:shim atIndex:head.location + head.length];
        return [m dataUsingEncoding:NSUTF8StringEncoding];
    }
    return [[shim stringByAppendingString:html] dataUsingEncoding:NSUTF8StringEncoding];
}

- (void)finishSyntheticHTML:(NSData *)data forURL:(NSURL *)url
{
    NSHTTPURLResponse *resp = [[NSHTTPURLResponse alloc] initWithURL:url statusCode:200 HTTPVersion:@"HTTP/1.1"
                                                        headerFields:@{ @"Content-Type": @"text/html; charset=utf-8",
                                                                        @"Cache-Control": @"no-store" }];
    [self.client URLProtocol:self didReceiveResponse:resp cacheStoragePolicy:NSURLCacheStorageNotAllowed];
    [self.client URLProtocol:self didLoadData:data];
    [self.client URLProtocolDidFinishLoading:self];
}

- (BOOL)checkAndHandleResultURL:(NSURL *)url
{
    if (!url) return NO;
    NSString *abs = url.absoluteString ?: @"";
    NSString *host = [url.host lowercaseString];
    NSString *path = url.path ?: @"";

    if ([host isEqualToString:@"web.grindr.com"] && [path isEqualToString:@"/__open_grind_oauth__"]) {
        NSDictionary *q = [TNUtils parseQuery:url.query ?: @""];
        NSString *tok = [q objectForKey:@"token"];
        NSString *err = [q objectForKey:@"error"];
        if (tok.length) [OGOAuthURLProtocol deliverToken:tok error:nil];
        else [OGOAuthURLProtocol deliverToken:nil error:err ?: @"Sign-in failed"];
        [self finishSyntheticHTML:[@"<html><body style='background:#121215;color:#ffb300;font-family:sans-serif;padding:30px;text-align:center;'><h3>Authorized! Returning to OGrind...</h3></body></html>" dataUsingEncoding:NSUTF8StringEncoding] forURL:url];
        return YES;
    }

    if ([host isEqualToString:@"web.grindr.com"] || [[url.scheme lowercaseString] isEqualToString:@"storagerelay"]) {
        NSString *tok = [OGOAuthURLProtocol extractAccessTokenFromString:abs];
        if (tok.length) {
            [OGOAuthURLProtocol deliverToken:tok error:nil];
            [self finishSyntheticHTML:[@"<html><body style='background:#121215;color:#ffb300;font-family:sans-serif;padding:30px;text-align:center;'><h3>Authorized! Returning to OGrind...</h3></body></html>" dataUsingEncoding:NSUTF8StringEncoding] forURL:url];
            return YES;
        }
        if ([abs rangeOfString:@"error="].location != NSNotFound) {
            NSDictionary *q = [TNUtils parseQuery:(url.fragment.length ? url.fragment : url.query) ?: @""];
            NSString *err = [q objectForKey:@"error_description"] ?: [q objectForKey:@"error"] ?: @"Authorization declined";
            [OGOAuthURLProtocol deliverToken:nil error:err];
            [self finishSyntheticHTML:[@"<html><body style='background:#121215;color:#ff6b6b;font-family:sans-serif;padding:30px;text-align:center;'><h3>Authorization cancelled</h3></body></html>" dataUsingEncoding:NSUTF8StringEncoding] forURL:url];
            return YES;
        }
    }
    return NO;
}

- (void)startLoading
{
    NSURL *url = self.request.URL;
    if ([self checkAndHandleResultURL:url]) return;

    NSString *host = [url.host lowercaseString];
    NSString *path = url.path ?: @"";
    if (g_oauthMode == OGOAuthProtocolModeGoogle && [host isEqualToString:@"web.grindr.com"] && ([path isEqualToString:@""] || [path isEqualToString:@"/"])) {
        [self finishSyntheticHTML:[self googleHelperHTMLData] forURL:url];
        return;
    }

    TNHTTPRequest *req = [[TNHTTPRequest alloc] initWithMethod:self.request.HTTPMethod ?: @"GET" URL:url];
    req.body = self.request.HTTPBody;
    req.connectTimeout = 15;
    req.readTimeout = 30;
    req.verifyTLS = [TNSettings verifyTLS];

    NSMutableDictionary *headers = [NSMutableDictionary dictionary];
    NSDictionary *orig = self.request.allHTTPHeaderFields;
    for (NSString *k in orig) {
        if ([[k lowercaseString] isEqualToString:@"x-requested-with"]) continue;
        OGLegacyDictionarySet(headers, k, [orig objectForKey:k]);
    }
    OGLegacyDictionarySet(headers, @"User-Agent", kOGDesktopSafariUA);

    NSArray *cookies = [[NSHTTPCookieStorage sharedHTTPCookieStorage] cookiesForURL:url];
    if (cookies.count) {
        NSDictionary *cookieHeaders = [NSHTTPCookie requestHeaderFieldsWithCookies:cookies];
        NSString *cookieVal = [cookieHeaders objectForKey:@"Cookie"];
        if (cookieVal.length) OGLegacyDictionarySet(headers, @"Cookie", cookieVal);
    }
    req.headers = headers;

    __weak typeof(self) weakSelf = self;
    __weak TNHTTPRequest *weakReq = req;
    req.onComplete = ^(NSError *error) {
        typeof(self) strongSelf = weakSelf;
        TNHTTPRequest *r = weakReq;
        if (!strongSelf || strongSelf.cancelled) return;
        if (error) {
            [strongSelf.client URLProtocol:strongSelf didFailWithError:error];
            return;
        }
        for (NSString *sc in r.setCookieHeaders) {
            NSArray *parsed = [NSHTTPCookie cookiesWithResponseHeaderFields:@{ @"Set-Cookie": sc } forURL:url];
            for (NSHTTPCookie *c in parsed) {
                [[NSHTTPCookieStorage sharedHTTPCookieStorage] setCookie:c];
            }
        }
        NSInteger status = r.statusCode;
        NSDictionary *respHeaders = r.responseHeaders ?: @{};
        if (status >= 300 && status < 400) {
            NSString *loc = [respHeaders objectForKey:@"location"];
            NSURL *nextURL = loc.length ? [[NSURL URLWithString:loc relativeToURL:url] absoluteURL] : nil;
            if (nextURL) {
                if ([strongSelf checkAndHandleResultURL:nextURL]) return;
                NSMutableURLRequest *nextReq = [strongSelf.request mutableCopy];
                nextReq.URL = nextURL;
                if (status == 303 || ((status == 301 || status == 302) && ![strongSelf.request.HTTPMethod isEqualToString:@"GET"])) {
                    nextReq.HTTPMethod = @"GET";
                    nextReq.HTTPBody = nil;
                }
                [NSURLProtocol setProperty:@YES forKey:kOGOAuthHandledKey inRequest:nextReq];
                NSHTTPURLResponse *redirResp = [[NSHTTPURLResponse alloc] initWithURL:url statusCode:status HTTPVersion:@"HTTP/1.1" headerFields:respHeaders];
                [strongSelf.client URLProtocol:strongSelf wasRedirectedToRequest:nextReq redirectResponse:redirResp];
                return;
            }
        }

        NSString *ct = [respHeaders objectForKey:@"content-type"] ?: @"application/octet-stream";
        NSMutableDictionary *cleanHeaders = [NSMutableDictionary dictionaryWithDictionary:respHeaders];
        [cleanHeaders removeObjectForKey:@"content-encoding"];
        [cleanHeaders removeObjectForKey:@"transfer-encoding"];
        [cleanHeaders removeObjectForKey:@"content-security-policy"];
        [cleanHeaders removeObjectForKey:@"content-security-policy-report-only"];
        [cleanHeaders removeObjectForKey:@"x-frame-options"];

        NSData *body = [strongSelf injectRelayScriptIfNeeded:r.responseBody url:url contentType:ct];
        NSHTTPURLResponse *resp = [[NSHTTPURLResponse alloc] initWithURL:url statusCode:status HTTPVersion:@"HTTP/1.1" headerFields:cleanHeaders];
        [strongSelf.client URLProtocol:strongSelf didReceiveResponse:resp cacheStoragePolicy:NSURLCacheStorageNotAllowed];
        if (body.length) [strongSelf.client URLProtocol:strongSelf didLoadData:body];
        [strongSelf.client URLProtocolDidFinishLoading:strongSelf];
    };

    self.httpRequest = req;
    [req start];
}

- (void)stopLoading
{
    self.cancelled = YES;
    [self.httpRequest cancel];
    self.httpRequest = nil;
}

@end
