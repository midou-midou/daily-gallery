/* ==========================================================================
   Daily Gallery — Initial Demo State & Sample Data
   Covers every entity in specs/001-daily-photo-spaces/spec.md:
   - Users (Creator + Ordinary Member)
   - Multiple independent Spaces (separate members, invites, photos, 24h quotas)
   - Rolling 168h (7-day) photos: with location, without location, same-coordinate cluster,
     and near-expiration photo to verify 168h removal
   - Phone albums for Auto Share (authorized, partial auth, deleted/unavailable)
   - Manual photo library candidates (with/without EXIF GPS)
   ========================================================================== */

(function (global) {
  const HOUR_MS = 60 * 60 * 1000;
  const BASE_NOW = new Date('2026-12-05T16:00:00+08:00').getTime();

  const USERS = {
    owner: {
      id: 'u_linxia',
      name: '林夏',
      initial: '夏',
      email: 'linxia@dailygallery.app',
      avatarClass: '',
    },
    member: {
      id: 'u_chenyu',
      name: '陈屿',
      initial: '屿',
      email: 'chenyu@dailygallery.app',
      avatarClass: 'alt-1',
    },
    momo: {
      id: 'u_momo',
      name: '周墨',
      initial: '墨',
      email: 'zhoumo@dailygallery.app',
      avatarClass: 'alt-2',
    },
  };

  // Device photo library (never modified/deleted by app per FR-022)
  const DEVICE_ALBUMS = [
    {
      id: 'alb_kyoto',
      name: '京都胶片',
      status: 'authorized',
      statusLabel: '已授权 · 4 张可读静态图',
      photoIds: ['lib_1', 'lib_2', 'lib_4', 'lib_6'],
    },
    {
      id: 'alb_coffee',
      name: '周末咖啡与早午餐',
      status: 'authorized',
      statusLabel: '已授权 · 3 张可读静态图（含重叠去重）',
      photoIds: ['lib_1', 'lib_2', 'lib_5'],
    },
    {
      id: 'alb_coast',
      name: '海边与山野',
      status: 'partial',
      statusLabel: '部分授权 · 仅 2 张可读静态图',
      photoIds: ['lib_4', 'lib_7'],
    },
    {
      id: 'alb_deleted',
      name: '旧旅行相簿',
      status: 'unavailable',
      statusLabel: '相簿已被删除或撤回权限 · 0 张可用',
      photoIds: [],
    },
  ];

  const DEFAULT_GLOBE_REGION = {
    name: '京都 · 鸭川三条区域',
    lat: 35.00892,
    lng: 135.77088,
    zoom: 19.0,
    pitch: 28,
    heading: -8,
  };

  const DEVICE_LIBRARY = [
    {
      id: 'lib_1',
      digest: 'sha256_coffee_window_01',
      src: './assets/photo-1.jpg',
      caption: '窗边手冲与树影',
      aspect: 'tall',
      exifLocation: { name: '木屋町·河岸咖啡馆', lat: 35.00906, lng: 135.77072 },
    },
    {
      id: 'lib_2',
      digest: 'sha256_brunch_matcha_02',
      src: './assets/photo-2.jpg',
      caption: '冰抹茶与牛角包',
      aspect: 'square',
      exifLocation: { name: '鸭川三条·河畔露台', lat: 35.00918, lng: 135.77112 },
    },
    {
      id: 'lib_3',
      digest: 'sha256_rainy_alley_03',
      src: './assets/photo-3.jpg',
      caption: '雨后石板路与纸灯笼',
      aspect: 'tall',
      exifLocation: { name: '先斗町·石板灯笼巷', lat: 35.00848, lng: 135.77108 },
    },
    {
      id: 'lib_4',
      digest: 'sha256_coast_sunset_04',
      src: './assets/photo-4.svg',
      caption: '落日河堤微风',
      aspect: 'tall',
      exifLocation: { name: '高濑川·西岸柳树桥', lat: 35.00858, lng: 135.77045 },
    },
    {
      id: 'lib_5',
      digest: 'sha256_dawn_lake_05',
      src: './assets/photo-5.svg',
      caption: '晨雾木栈道',
      aspect: 'square',
      exifLocation: null, // No shooting location -> lets user test manual map pick or skip!
    },
    {
      id: 'lib_6',
      digest: 'sha256_botanical_arch_06',
      src: './assets/photo-6.svg',
      caption: '三条大桥北岸光影',
      aspect: 'tall',
      exifLocation: { name: '鸭川·三条大桥北畔', lat: 35.00942, lng: 135.77122 },
    },
    {
      id: 'lib_7',
      digest: 'sha256_rooftop_dusk_07',
      src: './assets/photo-7.svg',
      caption: '暮色天台与远港',
      aspect: 'square',
      exifLocation: null,
    },
  ];

  // Named preset spots for manual globe/map pin-drop (Lv.19 local + global landmarks)
  const MAP_LANDMARKS = [
    { name: '木屋町·河岸咖啡馆', lat: 35.00906, lng: 135.77072 },
    { name: '鸭川·三条大桥', lat: 35.00912, lng: 135.77142 },
    { name: '先斗町·石板灯笼巷', lat: 35.00848, lng: 135.77108 },
    { name: '高濑川·西岸步道', lat: 35.00858, lng: 135.77045 },
    { name: '上海·外滩江畔', lat: 31.2400, lng: 121.4906 },
    { name: '东京·涩谷十字路口', lat: 35.6595, lng: 139.7004 },
    { name: '巴黎·塞纳河左岸', lat: 48.8534, lng: 2.3488 },
    { name: '旧金山·金门大桥', lat: 37.8199, lng: -122.4783 },
  ];

  function createInitialState() {
    return {
      now: BASE_NOW,
      currentView: 'timeline', // login | register | verify | timeline | map
      activeRole: 'owner', // owner | member
      activeSpaceId: 'sp_weekend',
      simEmptySpace: false,
      simMapError: false,
      simOffline: false,
      simLargeText: false,
      pendingAutoOfflineMissed: false,

      // Auth & Registration flow state (passwords never persisted across screen exit)
      auth: {
        loggedIn: true,
        loginEmail: '',
        loginCodeSent: false,
        registerDraft: {
          email: '',
          username: '',
        },
        verifyContext: {
          email: 'nova@example.com',
          username: 'Nova 🧑‍🚀',
          cooldownSec: 0,
        },
      },

      spaces: [
        {
          id: 'sp_weekend',
          name: '周末小分队',
          ownerId: 'u_linxia',
          inviteCode: 'DG7K9M',
          inviteGeneration: 1,
          revokedCodes: [],
          members: ['u_linxia', 'u_chenyu', 'u_momo'],
          // Per user sharing settings inside this space (FR-004, FR-008, FR-018)
          sharingSettings: {
            u_linxia: {
              mode: 'manual', // manual | auto
              paused: false,
              autoConsented: false,
              autoLocation: false, // Default OFF per FR-018
              selectedAlbumIds: ['alb_kyoto', 'alb_coffee'],
              lastPublishedAt: BASE_NOW - 3 * HOUR_MS, // Published 3h ago -> 21h left in 24h cooldown!
              lastContentDigest: 'sha256_coffee_window_01',
              lastError: null,
            },
            u_chenyu: {
              mode: 'auto',
              paused: false,
              autoConsented: true,
              autoLocation: true,
              selectedAlbumIds: ['alb_kyoto', 'alb_coast'],
              lastPublishedAt: BASE_NOW - 28 * HOUR_MS, // Published 28h ago -> Eligible NOW!
              lastContentDigest: 'sha256_rainy_alley_03',
              lastError: null,
            },
          },
          photos: [
            {
              id: 'ph_1',
              spaceId: 'sp_weekend',
              authorId: 'u_linxia',
              mode: 'manual',
              src: './assets/photo-1.jpg',
              caption: '窗边手冲与树影',
              publishedAt: BASE_NOW - 3 * HOUR_MS,
              expiresAt: BASE_NOW - 3 * HOUR_MS + 168 * HOUR_MS,
              location: { name: '木屋町·河岸咖啡馆', lat: 35.00906, lng: 135.77072, source: 'exif' },
            },
            {
              id: 'ph_2',
              spaceId: 'sp_weekend',
              authorId: 'u_momo',
              mode: 'manual',
              src: './assets/photo-2.jpg',
              caption: '冰抹茶与牛角包',
              publishedAt: BASE_NOW - 7 * HOUR_MS,
              expiresAt: BASE_NOW - 7 * HOUR_MS + 168 * HOUR_MS,
              // Exact same coordinate cluster as ph_1 to showcase FR-015 overlapping/same-point expansion!
              location: { name: '木屋町·河岸咖啡馆', lat: 35.00906, lng: 135.77072, source: 'exif' },
            },
            {
              id: 'ph_3',
              spaceId: 'sp_weekend',
              authorId: 'u_chenyu',
              mode: 'auto',
              src: './assets/photo-3.jpg',
              caption: '雨后石板路与纸灯笼',
              publishedAt: BASE_NOW - 28 * HOUR_MS,
              expiresAt: BASE_NOW - 28 * HOUR_MS + 168 * HOUR_MS,
              location: { name: '先斗町·石板灯笼巷', lat: 35.00848, lng: 135.77108, source: 'exif' },
            },
            {
              id: 'ph_4',
              spaceId: 'sp_weekend',
              authorId: 'u_linxia',
              mode: 'auto',
              src: './assets/photo-5.svg',
              caption: '晨雾木栈道（未共享位置）',
              publishedAt: BASE_NOW - 52 * HOUR_MS,
              expiresAt: BASE_NOW - 52 * HOUR_MS + 168 * HOUR_MS,
              // No location -> visible on Timeline, NOT on Map; author can manually add location (FR-017)
              location: null,
            },
            {
              id: 'ph_5',
              spaceId: 'sp_weekend',
              authorId: 'u_momo',
              mode: 'manual',
              src: './assets/photo-6.svg',
              caption: '三条大桥北岸光影',
              publishedAt: BASE_NOW - 98 * HOUR_MS,
              expiresAt: BASE_NOW - 98 * HOUR_MS + 168 * HOUR_MS,
              location: { name: '鸭川·三条大桥北畔', lat: 35.00942, lng: 135.77122, source: 'manual' },
            },
            {
              id: 'ph_6',
              spaceId: 'sp_weekend',
              authorId: 'u_chenyu',
              mode: 'manual',
              src: './assets/photo-4.svg',
              caption: '落日河堤微风',
              publishedAt: BASE_NOW - 163 * HOUR_MS, // Only 5 hours left before 168h expiration!
              expiresAt: BASE_NOW - 163 * HOUR_MS + 168 * HOUR_MS,
              location: { name: '高濑川·西岸柳树桥', lat: 35.00858, lng: 135.77045, source: 'exif' },
            },
          ],
        },
        {
          id: 'sp_family',
          name: '家里人的日常',
          ownerId: 'u_chenyu',
          inviteCode: 'FAM42H',
          inviteGeneration: 1,
          revokedCodes: [],
          members: ['u_chenyu', 'u_linxia'],
          sharingSettings: {
            u_linxia: {
              mode: 'manual',
              paused: false,
              autoConsented: false,
              autoLocation: false,
              selectedAlbumIds: ['alb_coffee'],
              lastPublishedAt: null, // Independent 24h quota per space -> Eligible NOW!
              lastContentDigest: null,
              lastError: null,
            },
            u_chenyu: {
              mode: 'manual',
              paused: false,
              autoConsented: false,
              autoLocation: false,
              selectedAlbumIds: ['alb_kyoto'],
              lastPublishedAt: BASE_NOW - 5 * HOUR_MS,
              lastContentDigest: 'sha256_rooftop_dusk_07',
              lastError: null,
            },
          },
          photos: [
            {
              id: 'ph_fam_1',
              spaceId: 'sp_family',
              authorId: 'u_chenyu',
              mode: 'manual',
              src: './assets/photo-7.svg',
              caption: '暮色天台与远港',
              publishedAt: BASE_NOW - 5 * HOUR_MS,
              expiresAt: BASE_NOW - 5 * HOUR_MS + 168 * HOUR_MS,
              location: { name: '御苑西侧露台', lat: 35.02540, lng: 135.76210, source: 'manual' },
            },
            {
              id: 'ph_fam_2',
              spaceId: 'sp_family',
              authorId: 'u_linxia',
              mode: 'manual',
              src: './assets/photo-1.jpg',
              caption: '午后林荫步道',
              publishedAt: BASE_NOW - 26 * HOUR_MS,
              expiresAt: BASE_NOW - 26 * HOUR_MS + 168 * HOUR_MS,
              location: { name: '御苑南门林荫道', lat: 35.02495, lng: 135.76245, source: 'exif' },
            },
          ],
        },
      ],
    };
  }

  global.DailyGalleryData = {
    HOUR_MS,
    BASE_NOW,
    USERS,
    DEVICE_ALBUMS,
    DEVICE_LIBRARY,
    MAP_LANDMARKS,
    DEFAULT_GLOBE_REGION,
    createInitialState,
  };
})(window);
