#import "ViewController.h"
#import "M3UParser.h"
#import "WebViewController.h"
#import <AVFoundation/AVFoundation.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@interface ViewController () <UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate, UIDocumentPickerDelegate>
@property (nonatomic, strong) NSArray<NTVChannel *> *allChannels;
@property (nonatomic, strong) NSArray<NSString *> *groups;
@property (nonatomic, strong) NSArray<NSArray<NTVChannel *> *> *sections;
@property (nonatomic, strong) NSMutableSet<NSString *> *favorites;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UISearchBar *searchBar;
@property (nonatomic, strong) UIButton *menuButton;
@property (nonatomic, strong) UIView *playerView;
@property (nonatomic, strong) AVPlayer *player;
@property (nonatomic, strong) AVPlayerLayer *playerLayer;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UIButton *favButton;
@property (nonatomic, strong) UIButton *backButton;
@property (nonatomic, strong) UIButton *importButton;
@property (nonatomic, strong) UIButton *prevButton;
@property (nonatomic, strong) UIButton *nextButton;
@property (nonatomic, strong) UIButton *scaleButton;
@property (nonatomic, assign) BOOL aspectFill;
@property (nonatomic, assign) NSInteger currentIndex;
@property (nonatomic, assign) NSInteger autoSwitchCount;
@property (nonatomic, strong) NSTimer *startupTimer;
@end

@implementation ViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    self.favorites = [NSMutableSet setWithArray:[ud arrayForKey:@"ntv_favorites"] ?: @[]];
    NSString *custom = [ud stringForKey:@"ntv_custom_m3u"];
    if (custom.length) {
        [self loadChannelsFromText:custom];
    } else {
        NSMutableArray<NTVChannel *> *channels = [NSMutableArray array];
        [channels addObjectsFromArray:[M3UParser parseString:[self nativeWebviewPlaylist]]];
        [channels addObjectsFromArray:[M3UParser parseString:[self bundledPlaylist]]];
        self.allChannels = channels;
        [self rebuildSections];
    }
    [self buildListUI];
    [self buildPlayerUI];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(itemFailed:)
                                                 name:AVPlayerItemFailedToPlayToEndTimeNotification object:nil];
}

- (NSString *)bundledPlaylist {
    NSString *path = [[NSBundle mainBundle] pathForResource:@"channels" ofType:@"m3u"];
    return path ? [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil] : @"";
}

- (NSString *)nativeWebviewPlaylist {
    NSString *path = [[NSBundle mainBundle] pathForResource:@"ysp_channels" ofType:@"m3u"];
    NSString *raw = path ? [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil] : @"";
    NSMutableString *out = [NSMutableString stringWithString:@"#EXTM3U\n"];
    NSString *pending = nil;
    for (NSString *line in [raw componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]]) {
        NSString *s = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (s.length == 0) continue;
        if ([s hasPrefix:@"#EXTINF"]) { pending = s; continue; }
        if ([s hasPrefix:@"webview://"]) {
            if (pending) [out appendFormat:@"%@\n%@\n", pending, s];
            pending = nil;
        } else {
            pending = nil;
        }
    }
    return out;
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientations { return UIInterfaceOrientationMaskLandscape; }
- (BOOL)prefersStatusBarHidden { return YES; }

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat w = self.view.bounds.size.width, h = self.view.bounds.size.height;
    UIEdgeInsets safe = self.view.safeAreaInsets;
    CGFloat left = safe.left, right = w - safe.right, top = safe.top, bottom = h - safe.bottom;
    CGFloat listTop = top + 2;
    self.searchBar.frame = CGRectMake(left, listTop, MAX(0, right - left - 80), 48);
    self.menuButton.frame = CGRectMake(right - 78, listTop + 4, 78, 40);
    self.tableView.frame = CGRectMake(left, listTop + 50, right - left, MAX(0, bottom - listTop - 50));
    self.playerView.frame = self.view.bounds;
    self.playerLayer.frame = self.playerView.bounds;
    self.backButton.frame = CGRectMake(left + 8, top + 8, 62, 36);
    self.importButton.frame = CGRectMake(right - 112, top + 8, 52, 36);
    self.favButton.frame = CGRectMake(right - 56, top + 8, 48, 36);
    self.titleLabel.frame = CGRectMake(left + 78, top + 8, MAX(0, right - left - 78 - 120), 36);
    self.prevButton.frame = CGRectMake(left + 8, bottom - 46, 86, 38);
    self.nextButton.frame = CGRectMake(left + 102, bottom - 46, 86, 38);
    self.scaleButton.frame = CGRectMake(right - 96, bottom - 46, 88, 38);
}

#pragma mark - List UI

- (void)buildListUI {
    CGFloat w = self.view.bounds.size.width;
    self.searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, w - 84, 52)];
    self.searchBar.barStyle = UIBarStyleBlack;
    self.searchBar.placeholder = @"搜索频道或分组";
    self.searchBar.autocorrectionType = UITextAutocorrectionTypeNo;
    self.searchBar.delegate = self;
    [self.view addSubview:self.searchBar];

    self.menuButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.menuButton setTitle:@"频道源" forState:UIControlStateNormal];
    self.menuButton.titleLabel.font = [UIFont boldSystemFontOfSize:15];
    self.menuButton.tintColor = [UIColor whiteColor];
    self.menuButton.backgroundColor = [UIColor colorWithWhite:0.16 alpha:1];
    self.menuButton.layer.cornerRadius = 8;
    [self.menuButton addTarget:self action:@selector(importMenu) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.menuButton];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, 52, w, self.view.bounds.size.height - 52)
                                                  style:UITableViewStylePlain];
    self.tableView.backgroundColor = [UIColor blackColor];
    self.tableView.separatorColor = [UIColor colorWithWhite:0.16 alpha:1];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    [self.view addSubview:self.tableView];
}

- (void)loadChannelsFromText:(NSString *)text {
    self.allChannels = [M3UParser parseString:text];
    [self rebuildSections];
}

- (NSArray<NTVChannel *> *)flatChannels {
    NSMutableArray *flat = [NSMutableArray array];
    for (NSArray<NTVChannel *> *sec in self.sections) {
        for (NTVChannel *ch in sec) if (!ch.webview) [flat addObject:ch];
    }
    return flat;
}

- (void)rebuildSections {
    NSString *q = self.searchBar.text.lowercaseString;
    NSMutableArray<NTVChannel *> *filtered = [NSMutableArray array];
    for (NTVChannel *ch in self.allChannels) {
        if (q.length && ![ch.name.lowercaseString containsString:q]
            && ![ch.group.lowercaseString containsString:q]) continue;
        [filtered addObject:ch];
    }
    NSMutableArray<NSString *> *groups = [NSMutableArray array];
    NSMutableArray<NSArray<NTVChannel *> *> *sections = [NSMutableArray array];
    if (self.favorites.count) {
        NSMutableArray *favs = [NSMutableArray array];
        for (NTVChannel *ch in filtered) if ([self.favorites containsObject:ch.url]) [favs addObject:ch];
        if (favs.count) { [groups addObject:@"★ 收藏"]; [sections addObject:favs]; }
    }
    NSMutableDictionary<NSString *, NSMutableArray *> *byGroup = [NSMutableDictionary dictionary];
    NSMutableArray<NSString *> *order = [NSMutableArray array];
    for (NTVChannel *ch in filtered) {
        if (!byGroup[ch.group]) { byGroup[ch.group] = [NSMutableArray array]; [order addObject:ch.group]; }
        [byGroup[ch.group] addObject:ch];
    }
    for (NSString *g in order) { [groups addObject:g]; [sections addObject:byGroup[g]]; }
    self.groups = groups;
    self.sections = sections;
    [self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return self.groups.count; }
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section { return self.groups[section]; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return self.sections[section].count; }

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"cell"];
    NTVChannel *ch = self.sections[indexPath.section][indexPath.row];
    cell.textLabel.text = ch.name;
    cell.textLabel.textColor = [UIColor whiteColor];
    cell.detailTextLabel.text = [NSURL URLWithString:ch.url].host ?: @"";
    cell.detailTextLabel.textColor = [UIColor grayColor];
    cell.backgroundColor = [UIColor colorWithWhite:0.06 alpha:1];
    cell.selectionStyle = UITableViewCellSelectionStyleGray;
    cell.accessoryType = [self.favorites containsObject:ch.url] ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    [self playChannel:self.sections[indexPath.section][indexPath.row]];
}

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText { [self rebuildSections]; }
- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar { [searchBar resignFirstResponder]; }

#pragma mark - Player UI

- (void)buildPlayerUI {
    self.playerView = [[UIView alloc] initWithFrame:self.view.bounds];
    self.playerView.backgroundColor = [UIColor blackColor];
    self.playerView.hidden = YES;
    [self.view addSubview:self.playerView];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(togglePlayPause)];
    tap.numberOfTapsRequired = 1;
    [self.playerView addGestureRecognizer:tap];

    self.titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.titleLabel.textColor = [UIColor whiteColor];
    self.titleLabel.font = [UIFont boldSystemFontOfSize:18];
    self.titleLabel.text = @"网页电视";
    [self.playerView addSubview:self.titleLabel];

    self.backButton = [self addButtonWithTitle:@"返回" frame:CGRectZero action:@selector(closePlayer) to:self.playerView];
    self.importButton = [self addButtonWithTitle:@"导入" frame:CGRectZero action:@selector(importMenu) to:self.playerView];
    self.favButton = [self addButtonWithTitle:@"☆" frame:CGRectZero action:@selector(toggleFavorite) to:self.playerView];
    self.prevButton = [self addButtonWithTitle:@"上一台" frame:CGRectZero action:@selector(prevChannel) to:self.playerView];
    self.nextButton = [self addButtonWithTitle:@"下一台" frame:CGRectZero action:@selector(nextChannel) to:self.playerView];
    self.scaleButton = [self addButtonWithTitle:@"比例" frame:CGRectZero action:@selector(toggleScale) to:self.playerView];
}

- (UIButton *)addButtonWithTitle:(NSString *)title frame:(CGRect)frame action:(SEL)action to:(UIView *)parent {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    btn.frame = frame;
    btn.backgroundColor = [[UIColor blackColor] colorWithAlphaComponent:0.55];
    btn.tintColor = [UIColor whiteColor];
    btn.layer.cornerRadius = 8;
    [btn setTitle:title forState:UIControlStateNormal];
    [btn addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    [parent addSubview:btn];
    return btn;
}

- (void)playChannel:(NTVChannel *)ch {
    if (ch.webview) {
        [self.startupTimer invalidate];
        [self.player pause];
        self.playerView.hidden = YES;
        self.titleLabel.text = ch.name;
        NSString *page = [ch.url substringFromIndex:@"webview://".length];
        WebViewController *web = [[WebViewController alloc] initWithURL:[NSURL URLWithString:page] title:ch.name];
        web.modalPresentationStyle = UIModalPresentationFullScreen;
        [self presentViewController:web animated:YES completion:nil];
        return;
    }
    self.autoSwitchCount = 0;
    NSArray<NTVChannel *> *flat = [self flatChannels];
    self.currentIndex = [flat indexOfObjectPassingTest:^BOOL(NTVChannel *o, NSUInteger idx, BOOL *stop) {
        return [o.url isEqualToString:ch.url];
    }];
    self.titleLabel.text = ch.name;
    [self.favButton setTitle:([self.favorites containsObject:ch.url] ? @"★" : @"☆") forState:UIControlStateNormal];

    NSURL *url = [NSURL URLWithString:ch.url];
    if (!url) {
        NSString *encoded = [ch.url stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.URLFragmentAllowedCharacterSet];
        url = [NSURL URLWithString:encoded];
    }
    if (!url) { self.titleLabel.text = [NSString stringWithFormat:@"%@ · 地址无效", ch.name]; return; }
    AVPlayerItem *item = [AVPlayerItem playerItemWithURL:url];
    if (self.player) {
        [self.player replaceCurrentItemWithPlayerItem:item];
        [self.player play];
    } else {
        self.player = [AVPlayer playerWithPlayerItem:item];
        self.playerLayer = [AVPlayerLayer playerLayerWithPlayer:self.player];
        self.playerLayer.frame = self.playerView.bounds;
        self.playerLayer.videoGravity = self.aspectFill ? AVLayerVideoGravityResizeAspectFill : AVLayerVideoGravityResizeAspect;
        [self.playerView.layer addSublayer:self.playerLayer];
        [self.player play];
    }
    self.playerView.hidden = NO;
    [self armStartupWatchdog];
}

- (void)armStartupWatchdog {
    [self.startupTimer invalidate];
    __weak typeof(self) weak = self;
    self.startupTimer = [NSTimer scheduledTimerWithTimeInterval:9.0 repeats:NO block:^(NSTimer *timer) {
        [weak checkStartupFrame];
    }];
}

- (void)checkStartupFrame {
    AVPlayerItem *item = self.player.currentItem;
    if (item.status == AVPlayerItemStatusReadyToPlay && item.presentationSize.width > 0) return;
    [self autoNextOnFailure:@"无画面或加载超时"];
}

- (void)autoNextOnFailure:(NSString *)reason {
    [self.startupTimer invalidate];
    if (self.autoSwitchCount >= 3) {
        self.titleLabel.text = [NSString stringWithFormat:@"%@ · %@，请手动换台", self.titleLabel.text, reason];
        return;
    }
    NSArray<NTVChannel *> *flat = [self flatChannels];
    if (flat.count < 2) return;
    NSInteger keep = ++self.autoSwitchCount;
    NSInteger next = (self.currentIndex + 1) % (NSInteger)flat.count;
    NSString *failedTitle = self.titleLabel.text;
    [self playChannel:flat[next]];
    self.autoSwitchCount = keep;
    self.titleLabel.text = [NSString stringWithFormat:@"%@ → 自动切换：%@", failedTitle, flat[next].name];
}

- (void)closePlayer {
    [self.startupTimer invalidate];
    [self.player pause];
    self.playerView.hidden = YES;
    [self.searchBar resignFirstResponder];
}

- (void)togglePlayPause {
    if (!self.player) return;
    if (self.player.rate > 0) [self.player pause]; else [self.player play];
}

- (void)stepChannel:(NSInteger)delta {
    NSArray<NTVChannel *> *flat = [self flatChannels];
    if (!flat.count) return;
    NSInteger next = (self.currentIndex + delta + (NSInteger)flat.count) % (NSInteger)flat.count;
    [self playChannel:flat[next]];
}

- (void)prevChannel { [self stepChannel:-1]; }
- (void)nextChannel { [self stepChannel:1]; }

- (void)toggleScale {
    self.aspectFill = !self.aspectFill;
    self.playerLayer.videoGravity = self.aspectFill ? AVLayerVideoGravityResizeAspectFill : AVLayerVideoGravityResizeAspect;
}

- (void)toggleFavorite {
    NSArray<NTVChannel *> *flat = [self flatChannels];
    if (self.currentIndex < 0 || self.currentIndex >= (NSInteger)flat.count) return;
    NTVChannel *ch = flat[self.currentIndex];
    if ([self.favorites containsObject:ch.url]) [self.favorites removeObject:ch.url];
    else [self.favorites addObject:ch.url];
    [[NSUserDefaults standardUserDefaults] setObject:[self.favorites allObjects] forKey:@"ntv_favorites"];
    [self.favButton setTitle:([self.favorites containsObject:ch.url] ? @"★" : @"☆") forState:UIControlStateNormal];
    [self rebuildSections];
}

- (void)itemFailed:(NSNotification *)note {
    [self autoNextOnFailure:@"播放失败"];
}

#pragma mark - Source import

- (void)importMenu {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"频道源"
                                                                  message:@"导入 M3U 或在线更新"
                                                           preferredStyle:UIAlertControllerStyleActionSheet];
    [sheet addAction:[UIAlertAction actionWithTitle:@"从「文件」导入 .m3u" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypePlainText, UTTypeText] asCopy:YES];
        picker.delegate = self;
        [self presentViewController:picker animated:YES completion:nil];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"从网址更新" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        [self promptForURL];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"恢复内置 385 条 HLS 源" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        [[NSUserDefaults standardUserDefaults] removeObjectForKey:@"ntv_custom_m3u"];
        [self loadChannelsFromText:[self bundledPlaylist]];
        [self closePlayer];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = self.view;
    sheet.popoverPresentationController.sourceRect = CGRectMake(self.view.bounds.size.width - 40, 40, 1, 1);
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)promptForURL {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"输入 M3U 地址"
                                                                  message:@"支持 .m3u / .m3u8 / TXT 列表"
                                                           preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = @"https://example.com/list.m3u";
        tf.autocapitalizationType = UITextAutocapitalizationTypeNone;
        tf.keyboardType = UIKeyboardTypeURL;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"下载" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        NSString *value = alert.textFields.firstObject.text;
        NSURL *url = [NSURL URLWithString:value];
        if (!url) return;
        [[[NSURLSession sharedSession] dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
            if (!data) return;
            NSString *text = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
            if (!text) text = [[NSString alloc] initWithData:data encoding:NSISOLatin1StringEncoding];
            if (text.length) dispatch_async(dispatch_get_main_queue(), ^{
                [[NSUserDefaults standardUserDefaults] setObject:text forKey:@"ntv_custom_m3u"];
                [self loadChannelsFromText:text];
            });
        }] resume];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSURL *url = urls.firstObject;
    if (!url) return;
    [url startAccessingSecurityScopedResource];
    NSString *text = [NSString stringWithContentsOfURL:url encoding:NSUTF8StringEncoding error:nil];
    [url stopAccessingSecurityScopedResource];
    if (text.length) {
        [[NSUserDefaults standardUserDefaults] setObject:text forKey:@"ntv_custom_m3u"];
        [self loadChannelsFromText:text];
        [self closePlayer];
    }
}

@end
