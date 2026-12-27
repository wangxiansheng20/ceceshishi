#import "WebViewController.h"
#import <WebKit/WebKit.h>

@interface WebViewController () <WKNavigationDelegate>
@property (nonatomic, strong) WKWebView *webView;
@property (nonatomic, strong) NSURL *targetURL;
@property (nonatomic, copy) NSString *pageTitle;
@end

@implementation WebViewController

- (instancetype)initWithURL:(NSURL *)url title:(NSString *)title {
    if (self = [super init]) {
        _targetURL = url;
        _pageTitle = title ?: @"央视频道";
    }
    return self;
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientations { return UIInterfaceOrientationMaskLandscape; }
- (BOOL)prefersStatusBarHidden { return YES; }

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];
    WKWebViewConfiguration *config = [[WKWebViewConfiguration alloc] init];
    config.allowsInlineMediaPlayback = YES;
    config.mediaTypesRequiringUserActionForPlayback = WKAudiovisualMediaTypeNone;
    config.preferences.javaScriptCanOpenWindowsAutomatically = NO;
    self.webView = [[WKWebView alloc] initWithFrame:self.view.bounds configuration:config];
    self.webView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.webView.backgroundColor = [UIColor blackColor];
    self.webView.navigationDelegate = self;
    [self.view addSubview:self.webView];

    UIButton *back = [UIButton buttonWithType:UIButtonTypeSystem];
    back.frame = CGRectMake(12, 12, 70, 36);
    back.backgroundColor = [[UIColor blackColor] colorWithAlphaComponent:0.65];
    back.tintColor = [UIColor whiteColor];
    back.layer.cornerRadius = 8;
    [back setTitle:@"返回" forState:UIControlStateNormal];
    [back addTarget:self action:@selector(close) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:back];

    UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(92, 12, self.view.bounds.size.width - 180, 36)];
    label.text = self.pageTitle;
    label.textColor = [UIColor whiteColor];
    label.font = [UIFont boldSystemFontOfSize:16];
    label.adjustsFontSizeToFitWidth = YES;
    [self.view addSubview:label];

    [self.webView loadRequest:[NSURLRequest requestWithURL:self.targetURL]];
}

- (void)close {
    [self.webView stopLoading];
    [self dismissViewControllerAnimated:YES completion:nil];
}

@end
