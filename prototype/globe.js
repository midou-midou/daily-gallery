/* ==========================================================================
   Daily Gallery — CesiumJS-Style Interactive 3D Globe & Level-19 Map Engine
   Pure float64 3D spherical projection + smooth parabolic flyTo + 2.5D
   extruded Lv.19 regional architecture + optional live light tile overlay.
   Zero external runtime dependencies (works offline & in Figma Code Layers).
   ========================================================================== */

(function (global) {
  const EARTH_RADIUS_M = 6378137.0;
  const DEG2RAD = Math.PI / 180;
  const RAD2DEG = 180 / Math.PI;
  const MIN_ZOOM = 1.65;
  const MAX_ZOOM = 20.2;
  const GLOBE_PRESET_ZOOM = 2.15;
  const DEFAULT_REGIONAL_ZOOM = 19.0;

  function clamp(v, lo, hi) {
    return v < lo ? lo : v > hi ? hi : v;
  }

  function wrapLng(lng) {
    let x = ((lng + 180) % 360 + 360) % 360 - 180;
    return x === -180 ? 180 : x;
  }

  function shortestLngDelta(fromLng, toLng) {
    let d = wrapLng(toLng) - wrapLng(fromLng);
    if (d > 180) d -= 360;
    if (d < -180) d += 360;
    return d;
  }

  function easeInOutCubic(t) {
    return t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2;
  }

  function haversineMeters(lat1, lng1, lat2, lng2) {
    const p1 = lat1 * DEG2RAD;
    const p2 = lat2 * DEG2RAD;
    const dp = (lat2 - lat1) * DEG2RAD;
    const dl = (lng2 - lng1) * DEG2RAD;
    const a = Math.sin(dp / 2) ** 2 + Math.cos(p1) * Math.cos(p2) * Math.sin(dl / 2) ** 2;
    return 2 * EARTH_RADIUS_M * Math.asin(Math.min(1, Math.sqrt(a)));
  }

  /* ------------------------------------------------------------------------
     Simplified World Continents (Natural Cartographic Silhouettes [lng, lat])
     Used for crisp 3D Globe view (Lv.1.6 – Lv.9)
     ------------------------------------------------------------------------ */
  const WORLD_LANDMASSES = [
    // Eurasia (mainland)
    {
      fill: '#F2F0E8',
      points: [
        [-9, 37], [-9, 43], [-2, 43], [-5, 48], [2, 51], [8, 54], [10, 58],
        [5, 61], [15, 69], [28, 71], [44, 67], [60, 70], [74, 73], [104, 77],
        [135, 72], [168, 66], [173, 62], [160, 56], [142, 54], [136, 44],
        [129, 35], [126, 37], [121, 39], [122, 31], [119, 24], [109, 20],
        [109, 12], [103, 1], [99, 8], [96, 17], [89, 22], [80, 14], [77, 8],
        [72, 20], [67, 25], [57, 26], [49, 30], [59, 22], [52, 16], [44, 13],
        [35, 29], [36, 36], [27, 37], [23, 38], [18, 40], [13, 45], [5, 43],
        [-5, 36],
      ],
    },
    // Japan Archipelago (Honshu, Hokkaido, Kyushu)
    {
      fill: '#EFECE2',
      points: [
        [130.0, 31.3], [131.6, 32.0], [131.0, 33.8], [133.5, 34.4], [135.2, 34.2],
        [136.8, 34.6], [139.8, 35.1], [140.9, 36.2], [141.6, 39.5], [141.4, 41.3],
        [140.0, 40.5], [139.0, 37.9], [136.8, 36.9], [135.4, 35.6], [132.5, 35.2],
        [130.2, 33.6], [129.6, 32.5],
      ],
    },
    {
      fill: '#EFECE2',
      points: [
        [140.1, 41.6], [141.6, 42.3], [144.6, 43.3], [145.4, 44.3], [143.2, 44.8],
        [141.6, 45.4], [140.8, 43.4],
      ],
    },
    // Taiwan & Philippines
    {
      fill: '#F2F0E8',
      points: [[120.2, 22.0], [121.6, 22.8], [121.9, 25.2], [120.6, 24.4]],
    },
    {
      fill: '#F2F0E8',
      points: [
        [120.0, 18.4], [122.4, 18.2], [124.2, 13.0], [126.2, 7.2], [122.0, 6.8],
        [121.2, 12.2], [119.8, 15.6],
      ],
    },
    // UK & Ireland
    {
      fill: '#F2F0E8',
      points: [[-5.5, 50.1], [1.7, 51.3], [-1.5, 55.6], [-5.2, 58.6], [-6.1, 55.0], [-4.8, 51.5]],
    },
    // Africa
    {
      fill: '#F3EFE4',
      points: [
        [-6, 35.8], [10, 37], [12, 33], [25, 32], [33, 31], [43, 12], [51, 12],
        [41, -2], [40, -15], [35, -24], [28, -33], [18, -34], [14, -22],
        [12, -6], [9, 4], [-5, 5], [-17, 15], [-16, 23], [-9, 32],
      ],
    },
    // Madagascar
    {
      fill: '#F3EFE4',
      points: [[44, -25], [47, -25], [50, -13], [48, -13], [44, -19]],
    },
    // North America
    {
      fill: '#F2F0E8',
      points: [
        [-166, 60], [-156, 71], [-134, 69], [-108, 69], [-83, 68], [-64, 60],
        [-55, 52], [-66, 44], [-75, 35], [-81, 25], [-83, 30], [-97, 26],
        [-96, 19], [-87, 21], [-83, 10], [-78, 8], [-85, 11], [-93, 15],
        [-105, 20], [-112, 28], [-117, 32], [-124, 41], [-125, 49], [-136, 58],
        [-152, 59],
      ],
    },
    // Greenland
    {
      fill: '#EFF2F3',
      points: [
        [-44, 60], [-22, 70], [-18, 81], [-45, 83], [-68, 76], [-53, 66],
      ],
    },
    // South America
    {
      fill: '#F1EFE6',
      points: [
        [-78, 9], [-71, 12], [-60, 8], [-50, 1], [-35, -6], [-39, -15],
        [-43, -23], [-53, -34], [-65, -43], [-68, -55], [-74, -52], [-72, -36],
        [-70, -18], [-81, -5], [-79, 2],
      ],
    },
    // Australia
    {
      fill: '#F3EFE4',
      points: [
        [114, -22], [122, -17], [131, -12], [136, -12], [142, -11], [146, -18],
        [153, -27], [150, -37], [140, -38], [131, -32], [115, -34], [113, -27],
      ],
    },
    // New Zealand
    {
      fill: '#EFECE2',
      points: [[172, -35], [178, -38], [174, -41], [167, -46], [170, -42]],
    },
    // Indonesia (Sumatra, Java, Borneo, Sulawesi)
    {
      fill: '#F2F0E8',
      points: [[95, 5.5], [105, -5.8], [103, -6.4], [95, 3.8]],
    },
    {
      fill: '#F2F0E8',
      points: [[105.5, -6.2], [114.5, -8.3], [114.2, -8.8], [105.3, -6.8]],
    },
    {
      fill: '#F2F0E8',
      points: [[109, 1], [117, 6.5], [119, 1], [116, -3.5], [110, -2.5]],
    },
    // Antarctica cap
    {
      fill: '#F4F6F8',
      points: [
        [-180, -72], [-120, -74], [-60, -64], [0, -70], [60, -68], [120, -67], [180, -72],
        [180, -86], [-180, -86],
      ],
    },
  ];

  // Soft biogeographic green patches on globe
  const WORLD_GREENS = [
    [[12, 48], [32, 56], [56, 62], [44, 52], [22, 46]],
    [[98, 22], [116, 26], [119, 34], [106, 33], [99, 27]],
    [[-72, 2], [-52, -2], [-56, -12], [-70, -8]],
    [[11, 3], [28, 3], [29, -8], [14, -7]],
    [[-118, 56], [-86, 54], [-78, 45], [-108, 46]],
  ];

  /* ------------------------------------------------------------------------
     Kyoto Regional Geometry (Lv.10 – Lv.20) + Lv.19 Detailed Sanjo / Kiyamachi
     Real WGS84 Coordinates centered on 35.00892°N, 135.77088°E
     ------------------------------------------------------------------------ */

  // Kamo River polygon (flows N -> S around lng ~135.77142, ~42m wide)
  const KAMO_RIVER_POLY = [
    [135.77122, 35.0280], [135.77182, 35.0280],
    [135.77176, 35.0180], [135.77168, 35.0120],
    [135.77164, 35.0096], [135.77160, 35.0082],
    [135.77154, 35.0040], [135.77130, 34.9960],
    [135.77075, 34.9960], [135.77102, 35.0040],
    [135.77114, 35.0082], [135.77118, 35.0096],
    [135.77122, 35.0120], [135.77126, 35.0180],
  ];

  // Takasegawa Canal (narrow scenic canal parallel west of Kamo River, lng ~135.77052)
  const TAKASEGAWA_LINE = [
    [135.77068, 35.0135],
    [135.77062, 35.0108],
    [135.77056, 35.0091],
    [135.77051, 35.0080],
    [135.77044, 35.0062],
    [135.77036, 35.0030],
  ];

  // Regional Parks & Riverbanks
  const REGIONAL_PARKS = [
    // Imperial Palace Park (御苑绿地)
    {
      name: '御苑绿地',
      poly: [
        [135.7595, 35.0290], [135.7660, 35.0290], [135.7660, 35.0215], [135.7595, 35.0215],
      ],
    },
    // Kamo River West Bank Promenade (鸭川西岸草坡)
    {
      poly: [
        [135.77104, 35.0110], [135.77120, 35.0110], [135.77115, 35.0070], [135.77099, 35.0070],
      ],
    },
    // Kamo River East Bank Promenade (鸭川东岸草坡)
    {
      poly: [
        [135.77160, 35.0110], [135.77184, 35.0110], [135.77178, 35.0070], [135.77155, 35.0070],
      ],
    },
    // Pocket Garden near Takasegawa
    {
      poly: [
        [135.77018, 35.00898], [135.77045, 35.00898], [135.77045, 35.00874], [135.77018, 35.00874],
      ],
    },
    // Higashiyama foothills
    {
      name: '东山绿地',
      poly: [
        [135.7810, 35.0160], [135.7920, 35.0140], [135.7900, 34.9960], [135.7795, 34.9980],
      ],
    },
  ];

  // Arterial & Street Network (real WGS84 coords)
  const REGIONAL_ROADS = [
    // 三条通 (Sanjo-dori — major E-W avenue & Sanjo Ohashi bridge)
    { widthM: 12.5, major: true, name: '三条通', pts: [[135.7550, 35.00912], [135.7706, 35.00912], [135.7720, 35.00912], [135.7850, 35.00915]] },
    // 河原町通 (Kawaramachi-dori — major N-S avenue)
    { widthM: 13.0, major: true, name: '河原町通', pts: [[135.76952, 35.0220], [135.76952, 35.00912], [135.76948, 34.9980]] },
    // 川端通 (Kawabata-dori — major N-S east bank road)
    { widthM: 11.5, major: true, name: '川端通', pts: [[135.77202, 35.0220], [135.77196, 35.00912], [135.77185, 34.9980]] },
    // 御池通 (Oike-dori)
    { widthM: 13.5, major: true, name: '御池通', pts: [[135.7550, 35.01105], [135.7820, 35.01105]] },
    // 四条通 (Shijo-dori)
    { widthM: 13.0, major: true, name: '四条通', pts: [[135.7550, 35.0038], [135.7820, 35.0038]] },
    // 木屋町通 (Kiyamachi-dori — charming riverside street along Takasegawa)
    { widthM: 6.2, major: false, name: '木屋町通', pts: [[135.77065, 35.0120], [135.77058, 35.00912], [135.77049, 35.0072], [135.77038, 35.0038]] },
    // 先斗町 (Pontocho — intimate lantern stone alley)
    { widthM: 3.6, major: false, name: '先斗町', pts: [[135.77097, 35.00912], [135.77093, 35.0078], [135.77087, 35.0040]] },
    // Fine Lv.19 cross alleys in Sanjo / Kiyamachi block
    { widthM: 4.5, major: false, pts: [[135.76952, 35.00985], [135.77105, 35.00985]] },
    { widthM: 4.2, major: false, pts: [[135.76952, 35.00950], [135.77108, 35.00950]] },
    { widthM: 4.4, major: false, pts: [[135.76952, 35.00862], [135.77102, 35.00862]] },
    { widthM: 4.2, major: false, pts: [[135.76952, 35.00822], [135.77098, 35.00822]] },
    { widthM: 4.0, major: false, pts: [[135.76952, 35.00778], [135.77096, 35.00778]] },
    { widthM: 5.0, major: false, pts: [[135.77005, 35.01020], [135.77002, 35.00740]] },
    // East bank side streets
    { widthM: 5.0, major: false, pts: [[135.77196, 35.00960], [135.77340, 35.00960]] },
    { widthM: 5.0, major: false, pts: [[135.77192, 35.00855], [135.77340, 35.00855]] },
    { widthM: 4.5, major: false, pts: [[135.77255, 35.01040], [135.77250, 35.00760]] },
    // Gyoen West (sp_family Lv.19 streets)
    { widthM: 10.0, major: true, pts: [[135.7618, 35.0270], [135.7618, 35.0235]] },
    { widthM: 8.5, major: true, pts: [[135.7600, 35.0251], [135.7645, 35.0251]] },
    { widthM: 5.5, major: false, pts: [[135.7625, 35.0265], [135.7625, 35.0240]] },
    { widthM: 5.0, major: false, pts: [[135.7608, 35.0257], [135.7636, 35.0257]] },
  ];

  // Level 19 Architectural 2.5D Buildings (real WGS84 footprints + height in meters)
  // Generates crisp CesiumJS-like extruded blocks around the Sanjo/Kiyamachi & Gyoen areas
  function makeRectBuilding(cLng, cLat, wMeters, dMeters, heightM, tone = 0) {
    const dLat = (dMeters / 2) / 111111;
    const dLng = (wMeters / 2) / (111111 * Math.cos(cLat * DEG2RAD));
    return {
      cLng,
      cLat,
      heightM,
      tone,
      poly: [
        [cLng - dLng, cLat - dLat],
        [cLng + dLng, cLat - dLat],
        [cLng + dLng, cLat + dLat],
        [cLng - dLng, cLat + dLat],
      ],
    };
  }

  const LV19_BUILDINGS = [
    // Kiyamachi / Pontocho North-West of Sanjo Bridge
    makeRectBuilding(135.77076, 35.00933, 14, 15, 11, 0),
    makeRectBuilding(135.77078, 35.00966, 15, 14, 14, 1),
    makeRectBuilding(135.77030, 35.00934, 18, 16, 16, 0),
    makeRectBuilding(135.77030, 35.00968, 19, 15, 19, 1),
    makeRectBuilding(135.76980, 35.00934, 20, 18, 22, 0),
    makeRectBuilding(135.76980, 35.00970, 18, 16, 18, 1),
    makeRectBuilding(135.77076, 35.01005, 16, 17, 13, 0),
    makeRectBuilding(135.77028, 35.01006, 20, 18, 20, 1),

    // Kiyamachi Cafe & South-West of Sanjo Bridge (around ph_1, ph_2, ph_6)
    makeRectBuilding(135.77074, 35.00894, 13, 14, 10, 0), // 木屋町·河岸咖啡馆 block
    makeRectBuilding(135.77075, 35.00875, 12, 13, 9, 1),
    makeRectBuilding(135.77074, 35.00844, 13, 16, 11, 0),
    makeRectBuilding(135.77072, 35.00802, 14, 17, 13, 1),
    makeRectBuilding(135.77070, 35.00756, 14, 16, 10, 0),

    // Pontocho lantern alley slim machiya row (around ph_3)
    makeRectBuilding(135.77103, 35.00886, 8, 15, 8, 1),
    makeRectBuilding(135.77101, 35.00846, 8, 16, 9, 0), // 先斗町石板巷
    makeRectBuilding(135.77099, 35.00804, 8, 16, 8, 1),
    makeRectBuilding(135.77096, 35.00760, 8, 15, 9, 0),

    // West of Takasegawa Canal (between Kawaramachi & Takasegawa)
    makeRectBuilding(135.77030, 35.00844, 18, 15, 15, 0),
    makeRectBuilding(135.77028, 35.00802, 19, 17, 18, 1),
    makeRectBuilding(135.77026, 35.00758, 18, 15, 14, 0),
    makeRectBuilding(135.76980, 35.00886, 20, 18, 24, 1),
    makeRectBuilding(135.76978, 35.00842, 21, 18, 21, 0),
    makeRectBuilding(135.76976, 35.00798, 20, 17, 19, 1),
    makeRectBuilding(135.76922, 35.00936, 18, 22, 25, 0),
    makeRectBuilding(135.76920, 35.00882, 18, 20, 22, 1),
    makeRectBuilding(135.76918, 35.00834, 18, 18, 20, 0),

    // East Bank of Kamo River (Sanjo Keihan side, around ph_5)
    makeRectBuilding(135.77224, 35.00938, 18, 18, 16, 0),
    makeRectBuilding(135.77226, 35.00984, 20, 19, 21, 1),
    makeRectBuilding(135.77222, 35.00884, 19, 18, 18, 1),
    makeRectBuilding(135.77220, 35.00830, 18, 18, 15, 0),
    makeRectBuilding(135.77282, 35.00936, 22, 20, 20, 1),
    makeRectBuilding(135.77280, 35.00882, 20, 18, 17, 0),

    // Gyoen West (sp_family Lv.19 buildings)
    makeRectBuilding(135.76212, 35.02542, 18, 16, 16, 0),
    makeRectBuilding(135.76214, 35.02482, 16, 16, 13, 1),
    makeRectBuilding(135.76145, 35.02540, 20, 18, 20, 1),
    makeRectBuilding(135.76145, 35.02480, 19, 17, 15, 0),
    makeRectBuilding(135.76278, 35.02538, 18, 16, 14, 0),
  ];

  // Individual Riverside Trees for Lv.19 detail
  const LV19_TREES = [
    [135.77112, 35.00948, 3.8], [135.77111, 35.00930, 3.2], [135.77110, 35.00892, 3.6],
    [135.77109, 35.00868, 3.0], [135.77107, 35.00836, 3.5], [135.77105, 35.00795, 3.3],
    [135.77170, 35.00954, 4.0], [135.77169, 35.00932, 3.5], [135.77167, 35.00890, 3.8],
    [135.77165, 35.00855, 3.4], [135.77163, 35.00818, 3.7],
    [135.77050, 35.00902, 2.8], [135.77048, 35.00878, 3.1], [135.77046, 35.00852, 2.9],
    [135.77043, 35.00822, 3.2], [135.77030, 35.00886, 4.2], [135.77036, 35.00882, 3.4],
    [135.76240, 35.02502, 4.2], [135.76252, 35.02492, 3.8], [135.76228, 35.02512, 3.5],
  ];

  // Crisp Cartographic Labels across LODs
  const MAP_LABELS = [
    // Global labels (Lv.1.6 – Lv.6.5)
    { text: '日本 · 京都', lng: 135.77, lat: 35.01, minZ: 1.6, maxZ: 7.5, size: 11, color: '#50524E', bold: true, minFront: 0.25 },
    { text: '上海', lng: 121.49, lat: 31.24, minZ: 2.5, maxZ: 7.5, size: 10, color: '#6E716C', minFront: 0.3 },
    { text: '东京', lng: 139.70, lat: 35.66, minZ: 3.0, maxZ: 7.5, size: 10, color: '#6E716C', minFront: 0.3 },
    { text: '巴黎', lng: 2.35, lat: 48.85, minZ: 2.6, maxZ: 7.0, size: 10, color: '#6E716C', minFront: 0.38 },
    { text: '旧金山', lng: -122.42, lat: 37.78, minZ: 2.2, maxZ: 7.0, size: 10, color: '#6E716C', minFront: 0.35 },
    { text: '亚洲', lng: 96.0, lat: 43.0, minZ: 1.6, maxZ: 4.4, size: 11, color: '#8A8B86', minFront: 0.32 },
    { text: '欧洲', lng: 18.0, lat: 52.0, minZ: 1.6, maxZ: 4.4, size: 11, color: '#8A8B86', minFront: 0.38 },
    { text: '北美洲', lng: -102.0, lat: 44.0, minZ: 1.6, maxZ: 4.4, size: 11, color: '#8A8B86', minFront: 0.35 },
    { text: '大洋洲', lng: 134.0, lat: -25.0, minZ: 1.6, maxZ: 4.4, size: 10, color: '#8A8B86', minFront: 0.32 },
    { text: '太平洋', lng: -165.0, lat: 18.0, minZ: 1.6, maxZ: 4.0, size: 10, color: '#6D93B0', minFront: 0.25 },

    // City / Regional labels (Lv.8 – Lv.16.5)
    { text: '京都 · 中京区', lng: 135.764, lat: 35.012, minZ: 8.0, maxZ: 15.8, size: 13, color: '#64625B', bold: true },
    { text: '鸭川', lng: 135.7714, lat: 35.0138, minZ: 11.5, maxZ: 17.5, size: 12, color: '#4E80A3', bold: true },
    { text: '御苑绿地', lng: 135.7628, lat: 35.0254, minZ: 11.0, maxZ: 18.5, size: 12, color: '#537A52', bold: true },
    { text: '东山 · 清水', lng: 135.783, lat: 35.002, minZ: 10.5, maxZ: 16.0, size: 12, color: '#6E6C65' },

    // Level 19 Neighborhood Street & POI Labels (Lv.16.8 – Lv.20.5)
    { text: '三条大桥', lng: 135.77140, lat: 35.00912, minZ: 16.8, maxZ: 20.5, size: 11, color: '#464540', bold: true },
    { text: '鸭川', lng: 135.77138, lat: 35.00852, minZ: 17.2, maxZ: 20.5, size: 12, color: '#4A7D9F', bold: true },
    { text: '木屋町通', lng: 135.77058, lat: 35.00948, minZ: 17.6, maxZ: 20.5, size: 10, color: '#68665F' },
    { text: '先斗町', lng: 135.77096, lat: 35.00822, minZ: 17.8, maxZ: 20.5, size: 10, color: '#68665F' },
    { text: '高濑川', lng: 135.77049, lat: 35.00802, minZ: 18.0, maxZ: 20.5, size: 10, color: '#5584A4' },
    { text: '三条通', lng: 135.77005, lat: 35.00912, minZ: 17.6, maxZ: 20.5, size: 10, color: '#5E5C56', bold: true },
    { text: '河原町通', lng: 135.76952, lat: 35.00875, minZ: 17.2, maxZ: 20.5, size: 10, color: '#5E5C56' },
    { text: '川端通', lng: 135.77196, lat: 35.00895, minZ: 17.2, maxZ: 20.5, size: 10, color: '#5E5C56' },
    { text: '御苑西步道', lng: 135.76230, lat: 35.02512, minZ: 17.0, maxZ: 20.5, size: 11, color: '#4E734D', bold: true },
  ];

  /* ------------------------------------------------------------------------
     Optional Live Light Raster Tile Cache (CartoDB Voyager, silent fallback)
     ------------------------------------------------------------------------ */
  const tileCache = new Map();
  const MAX_TILE_CACHE = 72;
  let tileFailureCount = 0;
  let tilesDisabled = false;

  function lngLatToTile(lng, lat, z) {
    const n = Math.pow(2, z);
    const x = ((lng + 180) / 360) * n;
    const latRad = clamp(lat, -85.0511, 85.0511) * DEG2RAD;
    const y = ((1 - Math.log(Math.tan(latRad) + 1 / Math.cos(latRad)) / Math.PI) / 2) * n;
    return { x, y };
  }

  function tileToLngLat(x, y, z) {
    const n = Math.pow(2, z);
    const lng = (x / n) * 360 - 180;
    const latRad = Math.atan(Math.sinh(Math.PI * (1 - (2 * y) / n)));
    return { lng, lat: latRad * RAD2DEG };
  }

  function requestTile(z, x, y, onLoaded) {
    if (tilesDisabled) return null;
    const n = Math.pow(2, z);
    const wx = ((x % n) + n) % n;
    if (y < 0 || y >= n) return null;
    const key = `${z}/${wx}/${y}`;
    const existing = tileCache.get(key);
    if (existing) {
      // Touch LRU
      tileCache.delete(key);
      tileCache.set(key, existing);
      return existing.status === 'ready' ? existing.img : null;
    }

    if (tileCache.size >= MAX_TILE_CACHE) {
      const oldestKey = tileCache.keys().next().value;
      tileCache.delete(oldestKey);
    }

    const entry = { status: 'loading', img: null };
    tileCache.set(key, entry);

    const sub = ['a', 'b', 'c', 'd'][(wx + y) & 3];
    const img = new Image();
    img.crossOrigin = 'anonymous';
    img.onload = () => {
      entry.status = 'ready';
      entry.img = img;
      tileFailureCount = 0;
      if (onLoaded) onLoaded();
    };
    img.onerror = () => {
      entry.status = 'error';
      tileFailureCount += 1;
      if (tileFailureCount >= 6) {
        // Offline / blocked by sandbox CSP: stop retrying, procedural map handles everything!
        tilesDisabled = true;
      }
    };
    img.src = `https://${sub}.basemaps.cartocdn.com/rastertiles/voyager/${z}/${wx}/${y}.png`;
    return null;
  }

  // Draw a textured triangle onto Canvas 2D using affine matrix (cleanly handles 3D tilt & globe)
  function drawTexturedTriangle(ctx, img, sx0, sy0, sx1, sy1, sx2, sy2, dx0, dy0, dx1, dy1, dx2, dy2) {
    const denom = (sx0 - sx2) * (sy1 - sy2) - (sx1 - sx2) * (sy0 - sy2);
    if (Math.abs(denom) < 1e-6) return;

    ctx.save();
    ctx.beginPath();
    ctx.moveTo(dx0, dy0);
    ctx.lineTo(dx1, dy1);
    ctx.lineTo(dx2, dy2);
    ctx.closePath();
    ctx.clip();

    const m11 = ((dx0 - dx2) * (sy1 - sy2) - (dx1 - dx2) * (sy0 - sy2)) / denom;
    const m12 = ((dx1 - dx2) * (sx0 - sx2) - (dx0 - dx2) * (sx1 - sx2)) / denom;
    const m21 = ((dy0 - dy2) * (sy1 - sy2) - (dy1 - dy2) * (sy0 - sy2)) / denom;
    const m22 = ((dy1 - dy2) * (sx0 - sx2) - (dy0 - dy2) * (sx1 - sx2)) / denom;
    const tx = dx2 - m11 * sx2 - m12 * sy2;
    const ty = dy2 - m21 * sx2 - m22 * sy2;

    ctx.transform(m11, m21, m12, m22, tx, ty);
    ctx.drawImage(img, 0, 0);
    ctx.restore();
  }

  /* ------------------------------------------------------------------------
     CesiumStyleGlobe Class
     ------------------------------------------------------------------------ */

  class CesiumStyleGlobe {
    constructor(options) {
      this.canvas = options.canvas;
      this.ctx = this.canvas.getContext('2d');
      this.width = options.width || 390;
      this.height = options.height || 844;
      this.dpr = Math.min(window.devicePixelRatio || 1, 2);
      this.interactive = options.interactive !== false;
      this.getOffline = options.getOffline || (() => false);
      this.getMapError = options.getMapError || (() => false);
      this.onCameraChange = options.onCameraChange || null;
      this.onTap = options.onTap || null;

      const cam = options.camera || {};
      this.camera = {
        lat: Number.isFinite(cam.lat) ? cam.lat : 35.00892,
        lng: Number.isFinite(cam.lng) ? cam.lng : 135.77088,
        zoom: Number.isFinite(cam.zoom) ? cam.zoom : DEFAULT_REGIONAL_ZOOM,
        pitch: Number.isFinite(cam.pitch) ? cam.pitch : 28,
        heading: Number.isFinite(cam.heading) ? cam.heading : -8,
      };

      this.photos = [];
      this.selectedPhotoIds = new Set();
      this._flight = null;
      this._velocity = { dLat: 0, dLng: 0 };
      this._rafId = null;
      this._needsRender = true;
      this._destroyed = false;

      // Pointer & multi-touch state
      this._pointers = new Map();
      this._dragState = null;
      this._pinchState = null;
      this._lastTapTime = 0;

      this.resize(this.width, this.height);
      if (this.interactive) {
        this._bindEvents();
      }
      this._scheduleRender();
    }

    resize(width, height) {
      this.width = Math.max(100, Math.round(width));
      this.height = Math.max(100, Math.round(height));
      this.dpr = Math.min(window.devicePixelRatio || 1, 2);
      this.canvas.width = Math.round(this.width * this.dpr);
      this.canvas.height = Math.round(this.height * this.dpr);
      this.canvas.style.width = `${this.width}px`;
      this.canvas.style.height = `${this.height}px`;
      this._scheduleRender();
    }

    setPhotos(photos, selectedPhotoIds = []) {
      this.photos = photos || [];
      this.selectedPhotoIds = new Set(selectedPhotoIds);
      this._scheduleRender();
    }

    /* ----- Core 3D Spherical + Perspective Projection Math ----- */

    _getCameraMetrics() {
      const z = clamp(this.camera.zoom, MIN_ZOOM, MAX_ZOOM);
      const lat0 = clamp(this.camera.lat, -85, 85) * DEG2RAD;
      const lng0 = wrapLng(this.camera.lng) * DEG2RAD;
      const headingRad = this.camera.heading * DEG2RAD;

      // CesiumJS behavior: gracefully flatten oblique pitch to 0° when pulling out to orbital space
      const pitchFactor = clamp((z - 4.2) / 5.0, 0, 1);
      const effectivePitchDeg = clamp(this.camera.pitch, 0, 54) * pitchFactor;
      const pitchRad = effectivePitchDeg * DEG2RAD;

      // Focal length in CSS pixels (~48° vertical FOV like CesiumJS)
      const f = Math.max(this.width, this.height) * 0.92;
      // Scale (pixels per meter at target)
      const worldPx = 256 * Math.pow(2, z);
      const mpp = (2 * Math.PI * EARTH_RADIUS_M) / worldPx;
      const D = f * mpp;

      return {
        z,
        lat0,
        lng0,
        sinLat0: Math.sin(lat0),
        cosLat0: Math.cos(lat0),
        headingRad,
        sinH: Math.sin(headingRad),
        cosH: Math.cos(headingRad),
        pitchRad,
        effectivePitchDeg,
        sinP: Math.sin(pitchRad),
        cosP: Math.cos(pitchRad),
        f,
        mpp,
        D,
        cx: this.width * 0.5,
        cy: this.height * 0.5,
      };
    }

    _toCamSpace(lat, lng, altMeters, cam) {
      const phi = lat * DEG2RAD;
      const lam = lng * DEG2RAD;
      const dLam = lam - cam.lng0;
      const sinPhi = Math.sin(phi);
      const cosPhi = Math.cos(phi);
      const sinDL = Math.sin(dLam);
      const cosDL = Math.cos(dLam);

      const e = cosPhi * sinDL;
      const n = sinPhi * cam.cosLat0 - cosPhi * cam.sinLat0 * cosDL;
      const dPhiHalf = (phi - cam.lat0) * 0.5;
      const dLamHalf = dLam * 0.5;
      const sinDPhi = Math.sin(dPhiHalf);
      const sinDLam = Math.sin(dLamHalf);
      const oneMinusU = 2 * (sinDPhi * sinDPhi + cosPhi * cam.cosLat0 * sinDLam * sinDLam);
      const u = 1 - oneMinusU;

      const xm = EARTH_RADIUS_M * e;
      const ym = EARTH_RADIUS_M * n;
      const zm = -EARTH_RADIUS_M * oneMinusU + altMeters;

      const x1 = xm * cam.cosH - ym * cam.sinH;
      const y1 = xm * cam.sinH + ym * cam.cosH;
      const z1 = zm;

      const horizonMargin =
        EARTH_RADIUS_M * (z1 + cam.D * cam.cosP) +
        z1 * cam.D * cam.cosP -
        y1 * cam.D * cam.sinP;

      const xc = x1;
      const yc = y1 * cam.cosP + z1 * cam.sinP;
      const zDepth = cam.D + y1 * cam.sinP - z1 * cam.cosP;
      return { xc, yc, zDepth, u, horizonMargin };
    }

    project(lat, lng, altMeters = 0, m = null) {
      const cam = m || this._getCameraMetrics();
      const v = this._toCamSpace(lat, lng, altMeters, cam);
      const visibleFront = v.horizonMargin >= -EARTH_RADIUS_M * 120;

      if (v.zDepth <= cam.D * 0.08) {
        return { x: -9999, y: -9999, visible: false, scale: 0, depth: v.zDepth, frontness: v.u };
      }

      const persp = cam.f / v.zDepth;
      return {
        x: cam.cx + v.xc * persp,
        y: cam.cy - v.yc * persp,
        visible: visibleFront,
        scale: cam.D / v.zDepth,
        depth: v.zDepth,
        frontness: v.u,
      };
    }

    unproject(screenX, screenY) {
      const cam = this._getCameraMetrics();
      const nx = (screenX - cam.cx) / cam.f;
      const ny = (cam.cy - screenY) / cam.f;

      // Ray direction in heading-aligned ENU frame
      let dx = nx;
      let dy = ny * cam.cosP + cam.sinP;
      let dz = ny * cam.sinP - cam.cosP;
      const len = Math.hypot(dx, dy, dz);
      dx /= len;
      dy /= len;
      dz /= len;

      // Ray origin from Earth center: O = (0, -D*sinP, R + D*cosP)
      const oy = -cam.D * cam.sinP;
      const oz = EARTH_RADIUS_M + cam.D * cam.cosP;

      const b = oy * dy + oz * dz;
      // c = ||O||^2 - R^2 = D^2 + 2*R*D*cosP (exact without R^2 cancellation!)
      const c = cam.D * cam.D + 2 * EARTH_RADIUS_M * cam.D * cam.cosP;
      const disc = b * b - c;
      if (disc < 0) return null; // Clicked empty sky/space outside Earth sphere

      const sqrtDisc = Math.sqrt(disc);
      // Citardauq formula prevents float cancellation when D << R (Lv.19!)
      const t = b < 0 ? c / (-b + sqrtDisc) : -b - sqrtDisc;
      if (t <= 0) return null;

      // Hit offset relative to target (0, 0, R)
      const x1 = t * dx;
      const y1 = oy + t * dy;
      const z1 = cam.D * cam.cosP + t * dz;

      // Undo heading rotation
      const xm = x1 * cam.cosH + y1 * cam.sinH;
      const ym = -x1 * cam.sinH + y1 * cam.cosH;

      // Unit sphere vector in local ENU -> back to global (lat, lng)
      const e = xm / EARTH_RADIUS_M;
      const n = ym / EARTH_RADIUS_M;
      const u = 1 + z1 / EARTH_RADIUS_M;
      const norm = Math.hypot(e, n, u) || 1;
      const eu = e / norm;
      const nu = n / norm;
      const uu = u / norm;

      const sinPhi = clamp(nu * cam.cosLat0 + uu * cam.sinLat0, -1, 1);
      const lat = Math.asin(sinPhi) * RAD2DEG;
      const dLam = Math.atan2(eu, uu * cam.cosLat0 - nu * cam.sinLat0);
      const lng = wrapLng(cam.lng0 * RAD2DEG + dLam * RAD2DEG);

      return { lat, lng };
    }

    getAltitudeMeters() {
      const cam = this._getCameraMetrics();
      return cam.D * cam.cosP;
    }

    formatTelemetry() {
      const z = this.camera.zoom;
      const alt = this.getAltitudeMeters();
      let altLabel;
      if (alt >= 1000000) altLabel = `${(alt / 1000).toFixed(0).replace(/\B(?=(\d{3})+(?!\d))/g, ',')} km`;
      else if (alt >= 10000) altLabel = `${(alt / 1000).toFixed(1)} km`;
      else if (alt >= 1000) altLabel = `${(alt / 1000).toFixed(2)} km`;
      else altLabel = `${Math.round(alt)} m`;

      const latAbs = Math.abs(this.camera.lat).toFixed(4);
      const lngAbs = Math.abs(this.camera.lng).toFixed(4);
      const latDir = this.camera.lat >= 0 ? 'N' : 'S';
      const lngDir = this.camera.lng >= 0 ? 'E' : 'W';

      return {
        zoom: z,
        zoomLabel: `Lv.${z.toFixed(1)}`,
        altLabel,
        coordLabel: `${latAbs}°${latDir} ${lngAbs}°${lngDir}`,
        isGlobeView: z < 6.2,
      };
    }

    /* ----- CesiumJS Smooth Camera Flight & Controls ----- */

    flyTo(target, durationMs = 760) {
      this._velocity.dLat = 0;
      this._velocity.dLng = 0;

      const from = { ...this.camera };
      const to = {
        lat: Number.isFinite(target.lat) ? clamp(target.lat, -82, 82) : from.lat,
        lng: Number.isFinite(target.lng) ? wrapLng(target.lng) : from.lng,
        zoom: Number.isFinite(target.zoom) ? clamp(target.zoom, MIN_ZOOM, MAX_ZOOM) : from.zoom,
        pitch: Number.isFinite(target.pitch) ? clamp(target.pitch, 0, 52) : from.pitch,
        heading: Number.isFinite(target.heading) ? target.heading : from.heading,
      };

      if (durationMs <= 16) {
        this.camera = to;
        this._flight = null;
        this._notifyChange();
        this._scheduleRender();
        return;
      }

      // Compute parabolic arc dip in zoom for long-distance CesiumJS flights
      const distM = haversineMeters(from.lat, from.lng, to.lat, to.lng);
      let midZoomDip = 0;
      if (distM > 50000) {
        // Cross-city / global flight arcs smoothly up to orbital view
        const requiredZoom = clamp(Math.log2((2 * Math.PI * EARTH_RADIUS_M) / (distM * 1.4)) - 1.5, 2.0, 14.0);
        const minEndpointZoom = Math.min(from.zoom, to.zoom);
        if (requiredZoom < minEndpointZoom) {
          midZoomDip = minEndpointZoom - requiredZoom;
        }
      } else if (distM > 400 && Math.min(from.zoom, to.zoom) > 16.5) {
        midZoomDip = 1.6;
      }

      let dHeading = ((to.heading - from.heading + 540) % 360) - 180;

      this._flight = {
        startTime: performance.now(),
        duration: durationMs,
        from,
        to,
        dLng: shortestLngDelta(from.lng, to.lng),
        dHeading,
        midZoomDip,
      };
      this._scheduleRender();
    }

    fitBounds(coords, options = {}) {
      if (!coords || coords.length === 0) {
        this.flyTo({ lat: 35.00892, lng: 135.77088, zoom: DEFAULT_REGIONAL_ZOOM, pitch: 28, heading: -8 }, options.duration ?? 700);
        return;
      }
      if (coords.length === 1) {
        this.flyTo({
          lat: coords[0].lat,
          lng: coords[0].lng,
          zoom: options.singleZoom ?? DEFAULT_REGIONAL_ZOOM,
          pitch: options.pitch ?? 28,
          heading: options.heading ?? -8,
        }, options.duration ?? 700);
        return;
      }

      // Circular mean for longitude so cross-antimeridian works cleanly
      let sinSum = 0;
      let cosSum = 0;
      let minLat = 90;
      let maxLat = -90;
      coords.forEach((c) => {
        sinSum += Math.sin(c.lng * DEG2RAD);
        cosSum += Math.cos(c.lng * DEG2RAD);
        if (c.lat < minLat) minLat = c.lat;
        if (c.lat > maxLat) maxLat = c.lat;
      });
      const centerLng = Math.atan2(sinSum, cosSum) * RAD2DEG;
      const centerLat = (minLat + maxLat) * 0.5;

      let maxSpanM = 0;
      coords.forEach((c) => {
        const d = haversineMeters(centerLat, centerLng, c.lat, c.lng);
        if (d > maxSpanM) maxSpanM = d;
      });

      const diameterM = Math.max(70, maxSpanM * 2.45);
      const targetPx = Math.min(this.width * 0.72, this.height * 0.44);
      const desiredMpp = diameterM / Math.max(120, targetPx);
      const computedZoom = Math.log2((2 * Math.PI * EARTH_RADIUS_M) / (256 * desiredMpp));
      const zoom = clamp(computedZoom, GLOBE_PRESET_ZOOM, options.maxZoom ?? DEFAULT_REGIONAL_ZOOM);

      this.flyTo({
        lat: centerLat,
        lng: centerLng,
        zoom,
        pitch: zoom < 7 ? 0 : (options.pitch ?? 26),
        heading: zoom < 7 ? 0 : (options.heading ?? -8),
      }, options.duration ?? 760);
    }

    zoomBy(delta, durationMs = 260) {
      const nextZoom = clamp(this.camera.zoom + delta, MIN_ZOOM, MAX_ZOOM);
      this.flyTo({ zoom: nextZoom }, durationMs);
    }

    toggleGlobeRegional(regionCenter) {
      if (this.camera.zoom < 7.0) {
        // Swoop straight into Level 19 regional map!
        this.flyTo({
          lat: regionCenter.lat,
          lng: regionCenter.lng,
          zoom: DEFAULT_REGIONAL_ZOOM,
          pitch: 28,
          heading: -8,
        }, 980);
      } else {
        // Pull back to full interactive 3D CesiumJS Earth sphere!
        this.flyTo({
          lat: clamp(this.camera.lat * 0.65, -45, 45),
          lng: this.camera.lng,
          zoom: GLOBE_PRESET_ZOOM,
          pitch: 0,
          heading: 0,
        }, 960);
      }
    }

    toggleTilt() {
      const nextPitch = this.camera.pitch > 12 ? 0 : 34;
      const nextHeading = nextPitch === 0 ? 0 : -12;
      this.flyTo({ pitch: nextPitch, heading: nextHeading }, 420);
    }

    /* ----- Interactive Pointer / Wheel / Touch Controls ----- */

    _bindEvents() {
      const el = this.canvas;

      this._onPointerDown = (e) => {
        if (e.button === 1) return;
        this._flight = null;
        this._velocity.dLat = 0;
        this._velocity.dLng = 0;

        el.setPointerCapture(e.pointerId);
        this._pointers.set(e.pointerId, { x: e.clientX, y: e.clientY });

        if (this._pointers.size === 1) {
          const isOrbitTilt = e.button === 2 || e.shiftKey;
          this._dragState = {
            pointerId: e.pointerId,
            startX: e.clientX,
            startY: e.clientY,
            lastX: e.clientX,
            lastY: e.clientY,
            moved: false,
            mode: isOrbitTilt ? 'orbit' : 'pan',
            lastTime: performance.now(),
          };
          this._pinchState = null;
        } else if (this._pointers.size === 2) {
          const pts = Array.from(this._pointers.values());
          this._pinchState = {
            startDist: Math.hypot(pts[1].x - pts[0].x, pts[1].y - pts[0].y) || 1,
            startZoom: this.camera.zoom,
            lastCenterX: (pts[0].x + pts[1].x) * 0.5,
            lastCenterY: (pts[0].y + pts[1].y) * 0.5,
          };
          this._dragState = null;
        }
      };

      this._onPointerMove = (e) => {
        if (!this._pointers.has(e.pointerId)) return;
        this._pointers.set(e.pointerId, { x: e.clientX, y: e.clientY });

        if (this._pointers.size === 2 && this._pinchState) {
          const pts = Array.from(this._pointers.values());
          const dist = Math.hypot(pts[1].x - pts[0].x, pts[1].y - pts[0].y) || 1;
          const ratio = dist / this._pinchState.startDist;
          this.camera.zoom = clamp(this._pinchState.startZoom + Math.log2(ratio), MIN_ZOOM, MAX_ZOOM);

          const cx = (pts[0].x + pts[1].x) * 0.5;
          const cy = (pts[0].y + pts[1].y) * 0.5;
          this._applyPanDelta(cx - this._pinchState.lastCenterX, cy - this._pinchState.lastCenterY, false);
          this._pinchState.lastCenterX = cx;
          this._pinchState.lastCenterY = cy;
          this._notifyChange();
          this._scheduleRender();
          return;
        }

        if (this._dragState && this._dragState.pointerId === e.pointerId) {
          const dx = e.clientX - this._dragState.lastX;
          const dy = e.clientY - this._dragState.lastY;
          const totalDist = Math.hypot(e.clientX - this._dragState.startX, e.clientY - this._dragState.startY);
          if (totalDist > 4) this._dragState.moved = true;

          if (this._dragState.mode === 'orbit') {
            this.camera.heading = ((this.camera.heading + dx * 0.35 + 540) % 360) - 180;
            this.camera.pitch = clamp(this.camera.pitch - dy * 0.28, 0, 52);
          } else {
            this._applyPanDelta(dx, dy, true);
          }

          this._dragState.lastX = e.clientX;
          this._dragState.lastY = e.clientY;
          this._dragState.lastTime = performance.now();
          this._notifyChange();
          this._scheduleRender();
        }
      };

      this._onPointerUp = (e) => {
        if (!this._pointers.has(e.pointerId)) return;
        this._pointers.delete(e.pointerId);
        try { el.releasePointerCapture(e.pointerId); } catch (_) {}

        if (this._dragState && this._dragState.pointerId === e.pointerId) {
          const wasMoved = this._dragState.moved;
          const dt = performance.now() - this._dragState.lastTime;
          if (dt > 90) {
            this._velocity.dLat = 0;
            this._velocity.dLng = 0;
          }
          this._dragState = null;

          if (!wasMoved) {
            const rect = el.getBoundingClientRect();
            const sx = e.clientX - rect.left;
            const sy = e.clientY - rect.top;
            const now = performance.now();
            const geo = this.unproject(sx, sy);

            if (now - this._lastTapTime < 300 && geo) {
              // Double-tap / double-click -> CesiumJS smooth fly-in zoom
              this._lastTapTime = 0;
              this.flyTo({
                lat: geo.lat,
                lng: geo.lng,
                zoom: clamp(this.camera.zoom + 2.2, MIN_ZOOM, MAX_ZOOM),
              }, 460);
            } else {
              this._lastTapTime = now;
              if (this.onTap) this.onTap(geo, sx, sy);
            }
          }
        }

        if (this._pointers.size < 2) {
          this._pinchState = null;
        }
        this._scheduleRender();
      };

      this._onWheel = (e) => {
        e.preventDefault();
        this._flight = null;
        this._velocity.dLat = 0;
        this._velocity.dLng = 0;

        const rect = el.getBoundingClientRect();
        const sx = e.clientX - rect.left;
        const sy = e.clientY - rect.top;
        const beforeGeo = this.unproject(sx, sy);

        const delta = clamp(-e.deltaY * 0.0028, -0.75, 0.75);
        this.camera.zoom = clamp(this.camera.zoom + delta, MIN_ZOOM, MAX_ZOOM);

        // Keep cursor anchor point stable when zooming on Earth surface
        if (beforeGeo && this.camera.zoom > 3.5) {
          const afterGeo = this.unproject(sx, sy);
          if (afterGeo) {
            this.camera.lat = clamp(this.camera.lat + (beforeGeo.lat - afterGeo.lat) * 0.75, -82, 82);
            this.camera.lng = wrapLng(this.camera.lng + shortestLngDelta(afterGeo.lng, beforeGeo.lng) * 0.75);
          }
        }

        this._notifyChange();
        this._scheduleRender();
      };

      this._onContextMenu = (e) => e.preventDefault();

      el.addEventListener('pointerdown', this._onPointerDown);
      el.addEventListener('pointermove', this._onPointerMove);
      el.addEventListener('pointerup', this._onPointerUp);
      el.addEventListener('pointercancel', this._onPointerUp);
      el.addEventListener('wheel', this._onWheel, { passive: false });
      el.addEventListener('contextmenu', this._onContextMenu);
    }

    _applyPanDelta(dx, dy, recordVelocity) {
      const cam = this._getCameraMetrics();
      const pitchComp = 1 / Math.max(0.45, cam.cosP);
      // Convert screen pixel drag into heading-compensated ENU meters
      const eastScreenM = -dx * cam.mpp;
      const northScreenM = dy * cam.mpp * pitchComp;

      const dEastM = eastScreenM * cam.cosH + northScreenM * cam.sinH;
      const dNorthM = -eastScreenM * cam.sinH + northScreenM * cam.cosH;

      const dLat = (dNorthM / EARTH_RADIUS_M) * RAD2DEG;
      const cosLat = Math.max(0.22, Math.cos(this.camera.lat * DEG2RAD));
      const dLng = (dEastM / (EARTH_RADIUS_M * cosLat)) * RAD2DEG;

      this.camera.lat = clamp(this.camera.lat + dLat, -82, 82);
      this.camera.lng = wrapLng(this.camera.lng + dLng);

      if (recordVelocity) {
        this._velocity.dLat = this._velocity.dLat * 0.45 + dLat * 0.55;
        this._velocity.dLng = this._velocity.dLng * 0.45 + dLng * 0.55;
      }
    }

    _notifyChange() {
      if (this.onCameraChange) {
        this.onCameraChange(this.camera, this.formatTelemetry());
      }
    }

    _scheduleRender() {
      this._needsRender = true;
      if (!this._rafId && !this._destroyed) {
        this._rafId = requestAnimationFrame((ts) => this._tick(ts));
      }
    }

    _tick(now) {
      this._rafId = null;
      if (this._destroyed) return;

      let keepAnimating = false;

      // Active CesiumJS flyTo animation
      if (this._flight) {
        const fl = this._flight;
        const rawT = clamp((now - fl.startTime) / fl.duration, 0, 1);
        const t = easeInOutCubic(rawT);

        this.camera.lat = fl.from.lat + (fl.to.lat - fl.from.lat) * t;
        this.camera.lng = wrapLng(fl.from.lng + fl.dLng * t);
        const linearZoom = fl.from.zoom + (fl.to.zoom - fl.from.zoom) * t;
        const arcDip = fl.midZoomDip * Math.sin(Math.PI * t);
        this.camera.zoom = clamp(linearZoom - arcDip, MIN_ZOOM, MAX_ZOOM);
        this.camera.pitch = fl.from.pitch + (fl.to.pitch - fl.from.pitch) * t;
        this.camera.heading = fl.from.heading + fl.dHeading * t;

        this._notifyChange();
        if (rawT < 1) {
          keepAnimating = true;
        } else {
          this._flight = null;
        }
      } else if (!this._dragState && !this._pinchState) {
        // Inertial globe spinning / panning momentum
        const speed = Math.hypot(this._velocity.dLat, this._velocity.dLng);
        if (speed > 1e-6) {
          this.camera.lat = clamp(this.camera.lat + this._velocity.dLat, -82, 82);
          this.camera.lng = wrapLng(this.camera.lng + this._velocity.dLng);
          this._velocity.dLat *= 0.90;
          this._velocity.dLng *= 0.90;
          this._notifyChange();
          keepAnimating = true;
        } else {
          this._velocity.dLat = 0;
          this._velocity.dLng = 0;
        }
      }

      this.drawFrame();

      if (keepAnimating) {
        this._scheduleRender();
      }
    }

    /* ----------------------------------------------------------------------
       Multi-LOD 3D Globe + Level 19 Regional Map Rendering Pipeline
       ---------------------------------------------------------------------- */

    drawFrame() {
      const ctx = this.ctx;
      const W = this.width;
      const H = this.height;
      const cam = this._getCameraMetrics();

      ctx.save();
      ctx.scale(this.dpr, this.dpr);

      if (this.getMapError()) {
        ctx.fillStyle = '#F4F3EE';
        ctx.fillRect(0, 0, W, H);
        ctx.restore();
        return;
      }

      const globeBlend = clamp((7.5 - cam.z) / 3.2, 0, 1);

      // 1. Sky / Orbital Space or Cartographic Land Backdrop
      if (globeBlend > 0.01) {
        const bgGrad = ctx.createRadialGradient(W * 0.5, H * 0.44, 30, W * 0.5, H * 0.48, Math.max(W, H) * 0.85);
        bgGrad.addColorStop(0, '#E8F1F8');
        bgGrad.addColorStop(0.55, '#F2F5F9');
        bgGrad.addColorStop(1, '#E4EBF2');
        ctx.fillStyle = bgGrad;
        ctx.fillRect(0, 0, W, H);

        // Subtle Cesium-like orbital grid rings in space backdrop
        this._drawOrbitalBackdropRings(ctx, W, H, globeBlend);
      } else {
        ctx.fillStyle = '#F4F3EE';
        ctx.fillRect(0, 0, W, H);
      }

      // 2. Compute exact 3D Earth sphere silhouette (when zoomed out or curved horizon visible)
      const sphereSilhouette = this._computeSphereSilhouette(cam);

      if (sphereSilhouette && sphereSilhouette.radiusPx < Math.max(W, H) * 3.5) {
        // Draw outer atmospheric Fresnel halo around 3D Earth sphere
        this._drawAtmosphereHalo(ctx, sphereSilhouette, globeBlend);

        // Clip inside 3D Earth sphere
        ctx.save();
        ctx.beginPath();
        ctx.arc(sphereSilhouette.cx, sphereSilhouette.cy, sphereSilhouette.radiusPx, 0, Math.PI * 2);
        ctx.clip();

        // Ocean surface with 3D sunlit spherical gradient
        const lightX = sphereSilhouette.cx - sphereSilhouette.radiusPx * 0.34;
        const lightY = sphereSilhouette.cy - sphereSilhouette.radiusPx * 0.34;
        const oceanGrad = ctx.createRadialGradient(
          lightX, lightY, sphereSilhouette.radiusPx * 0.08,
          sphereSilhouette.cx, sphereSilhouette.cy, sphereSilhouette.radiusPx * 1.06
        );
        oceanGrad.addColorStop(0, '#DCEEFB');
        oceanGrad.addColorStop(0.58, '#C6E1F4');
        oceanGrad.addColorStop(0.88, '#AECDE6');
        oceanGrad.addColorStop(1, '#96BAD8');
        ctx.fillStyle = oceanGrad;
        ctx.fillRect(0, 0, W, H);

        // Subtle 3D Graticule (lat/lng spherical lines)
        this._drawGraticule(ctx, cam, globeBlend);

        // Continents & Biogeographic Greens on 3D Sphere
        this._drawWorldContinents(ctx, cam);

        // Optional live light tiles blended on curved Earth
        if (cam.z >= 3.2 && !this.getOffline()) {
          this._drawLiveTiles(ctx, cam, Math.min(0.86, clamp((cam.z - 3.2) / 2.0, 0, 1)));
        }

        // Regional & Lv.19 Vector Layers if zoomed into region
        if (cam.z >= 8.5) {
          this._drawRegionalAndLv19(ctx, cam);
        }

        // 3D Spherical Limb Shading & Specular Highlight (gives genuine CesiumJS 3D globe volume)
        this._drawSphereShadingOverlay(ctx, sphereSilhouette, globeBlend);

        ctx.restore();

        // Crisp atmospheric rim border
        ctx.beginPath();
        ctx.arc(sphereSilhouette.cx, sphereSilhouette.cy, sphereSilhouette.radiusPx, 0, Math.PI * 2);
        ctx.strokeStyle = `rgba(128, 176, 214, ${(0.45 * globeBlend + 0.15).toFixed(2)})`;
        ctx.lineWidth = 1.5;
        ctx.stroke();
      } else {
        // Close-up Regional / Lv.19 Map Mode (Earth curvature fills entire viewport edge-to-edge)
        ctx.fillStyle = '#F4F3EE';
        ctx.fillRect(0, 0, W, H);

        // Optional live CartoDB light tiles underneath our crisp 2.5D buildings
        if (!this.getOffline()) {
          this._drawLiveTiles(ctx, cam, 0.72);
        }

        // Guaranteed crisp procedural multi-LOD cartography + Level 19 2.5D architecture
        this._drawRegionalAndLv19(ctx, cam);
      }

      // 3. Cartographic Place Labels
      this._drawLabels(ctx, cam);

      // 4. 3D Photo Ground Anchors, Pin Stems & Global Region Beacons
      this._drawPhotoGroundAnchors(ctx, cam, globeBlend);

      ctx.restore();
    }

    _computeSphereSilhouette(cam) {
      // Exact apparent radius & center of sphere of radius R viewed from O = (0, -D*sinP, R + D*cosP)
      const camDistFromCenter = Math.hypot(cam.D * cam.sinP, EARTH_RADIUS_M + cam.D * cam.cosP);
      if (camDistFromCenter <= EARTH_RADIUS_M * 1.0001) return null;

      // Center of Earth in camera space: vector from camera to Earth center (0, 0, 0)
      // -O = (0, D*sinP, -(R + D*cosP))
      // Dot with up (0, cosP, sinP) and forward (0, sinP, -cosP):
      const yc = -EARTH_RADIUS_M * cam.sinP;
      const zc = cam.D + EARTH_RADIUS_M * cam.cosP;
      if (zc <= 1) return null;

      const sinAlpha = EARTH_RADIUS_M / camDistFromCenter;
      const cosAlpha = Math.sqrt(Math.max(1e-9, 1 - sinAlpha * sinAlpha));
      const radiusPx = cam.f * (sinAlpha / cosAlpha);
      const cy = cam.cy - (yc / zc) * cam.f;

      return { cx: cam.cx, cy, radiusPx };
    }

    _drawOrbitalBackdropRings(ctx, W, H, alpha) {
      ctx.save();
      ctx.strokeStyle = `rgba(130, 162, 190, ${(0.12 * alpha).toFixed(3)})`;
      ctx.lineWidth = 1;
      ctx.setLineDash([4, 6]);
      const cx = W * 0.5;
      const cy = H * 0.5;
      [188, 232, 290].forEach((r) => {
        ctx.beginPath();
        ctx.ellipse(cx, cy, r, r * 0.42, -0.26, 0, Math.PI * 2);
        ctx.stroke();
      });
      ctx.setLineDash([]);
      ctx.restore();
    }

    _drawAtmosphereHalo(ctx, s, globeBlend) {
      const haloR = s.radiusPx * 1.18;
      const grad = ctx.createRadialGradient(s.cx, s.cy, s.radiusPx * 0.94, s.cx, s.cy, haloR);
      grad.addColorStop(0, `rgba(116, 178, 228, ${(0.34 * globeBlend + 0.08).toFixed(3)})`);
      grad.addColorStop(0.55, `rgba(154, 204, 240, ${(0.14 * globeBlend).toFixed(3)})`);
      grad.addColorStop(1, 'rgba(154, 204, 240, 0)');
      ctx.fillStyle = grad;
      ctx.beginPath();
      ctx.arc(s.cx, s.cy, haloR, 0, Math.PI * 2);
      ctx.fill();

      // Subtle grounded drop shadow beneath floating Earth
      if (globeBlend > 0.2) {
        ctx.save();
        ctx.fillStyle = `rgba(23, 38, 56, ${(0.08 * globeBlend).toFixed(3)})`;
        ctx.beginPath();
        ctx.ellipse(s.cx, s.cy + s.radiusPx + 24, s.radiusPx * 0.66, 12, 0, 0, Math.PI * 2);
        ctx.fill();
        ctx.restore();
      }
    }

    _drawSphereShadingOverlay(ctx, s, globeBlend) {
      if (globeBlend <= 0.02) return;
      // Soft atmospheric inner rim light + terminator curvature depth
      const rimGrad = ctx.createRadialGradient(
        s.cx - s.radiusPx * 0.25, s.cy - s.radiusPx * 0.28, s.radiusPx * 0.55,
        s.cx, s.cy, s.radiusPx
      );
      rimGrad.addColorStop(0, 'rgba(255, 255, 255, 0)');
      rimGrad.addColorStop(0.76, `rgba(24, 58, 92, ${(0.05 * globeBlend).toFixed(3)})`);
      rimGrad.addColorStop(0.93, `rgba(92, 152, 204, ${(0.18 * globeBlend).toFixed(3)})`);
      rimGrad.addColorStop(1, `rgba(255, 255, 255, ${(0.45 * globeBlend).toFixed(3)})`);
      ctx.fillStyle = rimGrad;
      ctx.beginPath();
      ctx.arc(s.cx, s.cy, s.radiusPx, 0, Math.PI * 2);
      ctx.fill();
    }

    _drawGraticule(ctx, cam, globeBlend) {
      const step = cam.z < 3.4 ? 30 : cam.z < 5.5 ? 15 : 5;
      ctx.save();
      ctx.lineWidth = 0.85;

      // Parallels (latitude lines)
      for (let lat = -60; lat <= 60; lat += step) {
        const isEquator = lat === 0;
        ctx.strokeStyle = isEquator
          ? `rgba(74, 124, 162, ${(0.28 * globeBlend + 0.06).toFixed(3)})`
          : `rgba(88, 134, 168, ${(0.16 * globeBlend + 0.03).toFixed(3)})`;
        ctx.beginPath();
        let penDown = false;
        for (let lng = -180; lng <= 180; lng += 6) {
          const p = this.project(lat, lng, 0, cam);
          if (p.visible && p.frontness > -0.02) {
            if (!penDown) {
              ctx.moveTo(p.x, p.y);
              penDown = true;
            } else {
              ctx.lineTo(p.x, p.y);
            }
          } else {
            penDown = false;
          }
        }
        ctx.stroke();
      }

      // Meridians (longitude lines)
      for (let lng = -180; lng < 180; lng += step) {
        ctx.strokeStyle = `rgba(88, 134, 168, ${(0.15 * globeBlend + 0.03).toFixed(3)})`;
        ctx.beginPath();
        let penDown = false;
        for (let lat = -84; lat <= 84; lat += 6) {
          const p = this.project(lat, lng, 0, cam);
          if (p.visible && p.frontness > -0.02) {
            if (!penDown) {
              ctx.moveTo(p.x, p.y);
              penDown = true;
            } else {
              ctx.lineTo(p.x, p.y);
            }
          } else {
            penDown = false;
          }
        }
        ctx.stroke();
      }

      ctx.restore();
    }

    // Sutherland-Hodgman polygon clipping in 3D camera space (prevents near-plane & globe-limb artifacts!)
    _clipPolygonByMetric(verts, metricFn) {
      if (verts.length < 3) return [];
      const out = [];
      for (let i = 0; i < verts.length; i++) {
        const curr = verts[i];
        const prev = verts[(i + verts.length - 1) % verts.length];
        const dc = metricFn(curr);
        const dp = metricFn(prev);
        const currIn = dc >= 0;
        const prevIn = dp >= 0;

        if (currIn !== prevIn) {
          const t = dp / (dp - dc);
          out.push({
            xc: prev.xc + (curr.xc - prev.xc) * t,
            yc: prev.yc + (curr.yc - prev.yc) * t,
            zDepth: prev.zDepth + (curr.zDepth - prev.zDepth) * t,
            u: prev.u + (curr.u - prev.u) * t,
          });
        }
        if (currIn) out.push(curr);
      }
      return out;
    }

    _drawGeoPolygon(ctx, points, cam, fillStyle, strokeStyle, lineWidth = 1, clipHorizon = false) {
      let verts = new Array(points.length);
      for (let i = 0; i < points.length; i++) {
        verts[i] = this._toCamSpace(points[i][1], points[i][0], 0, cam);
      }

      // Clip against 3D Earth horizon when rendering global continents
      if (clipHorizon) {
        const minU = Math.max(0.02, EARTH_RADIUS_M / (EARTH_RADIUS_M + cam.D) - 0.02);
        verts = this._clipPolygonByMetric(verts, (v) => v.u - minU);
        if (verts.length < 3) return;
      }

      // Clip against camera near plane so tilted Lv.19 rivers/parks never wrap behind camera!
      const minZ = cam.D * 0.14;
      verts = this._clipPolygonByMetric(verts, (v) => v.zDepth - minZ);
      if (verts.length < 3) return;

      ctx.beginPath();
      for (let i = 0; i < verts.length; i++) {
        const v = verts[i];
        const persp = cam.f / v.zDepth;
        const sx = cam.cx + v.xc * persp;
        const sy = cam.cy - v.yc * persp;
        if (i === 0) ctx.moveTo(sx, sy);
        else ctx.lineTo(sx, sy);
      }
      ctx.closePath();
      if (fillStyle) {
        ctx.fillStyle = fillStyle;
        ctx.fill();
      }
      if (strokeStyle) {
        ctx.strokeStyle = strokeStyle;
        ctx.lineWidth = lineWidth;
        ctx.stroke();
      }
    }

    _drawWorldContinents(ctx, cam) {
      ctx.save();
      WORLD_LANDMASSES.forEach((land) => {
        // Subdivide segments for smooth spherical curvature
        const dense = [];
        const pts = land.points;
        for (let i = 0; i < pts.length; i++) {
          const a = pts[i];
          const b = pts[(i + 1) % pts.length];
          dense.push(a);
          const steps = Math.min(8, Math.floor(Math.hypot(b[0] - a[0], b[1] - a[1]) / 6));
          for (let s = 1; s < steps; s++) {
            const f = s / steps;
            dense.push([a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f]);
          }
        }
        this._drawGeoPolygon(ctx, dense, cam, land.fill, '#B9C8D3', 0.95, true);
      });

      // Soft natural green landmass accents
      WORLD_GREENS.forEach((poly) => {
        this._drawGeoPolygon(ctx, poly, cam, 'rgba(205, 228, 198, 0.55)', null, 1, true);
      });
      ctx.restore();
    }

    _drawLiveTiles(ctx, cam, opacity) {
      if (tilesDisabled || opacity <= 0.02) return;
      const tileZ = clamp(Math.floor(cam.z), 3, 19);
      const centerTile = lngLatToTile(this.camera.lng, this.camera.lat, tileZ);
      const txCenter = Math.floor(centerTile.x);
      const tyCenter = Math.floor(centerTile.y);
      const radiusX = cam.z >= 15 ? 2 : 3;
      const radiusY = cam.z >= 15 ? 3 : 3;
      const n = Math.pow(2, tileZ);

      ctx.save();
      ctx.globalAlpha = opacity;

      for (let dy = -radiusY; dy <= radiusY; dy++) {
        for (let dx = -radiusX; dx <= radiusX; dx++) {
          const tx = txCenter + dx;
          const ty = tyCenter + dy;
          if (ty < 0 || ty >= n) continue;

          const img = requestTile(tileZ, tx, ty, () => this._scheduleRender());
          if (!img) continue;

          const nw = tileToLngLat(tx, ty, tileZ);
          const ne = tileToLngLat(tx + 1, ty, tileZ);
          const se = tileToLngLat(tx + 1, ty + 1, tileZ);
          const sw = tileToLngLat(tx, ty + 1, tileZ);

          const pNW = this.project(nw.lat, nw.lng, 0, cam);
          const pNE = this.project(ne.lat, ne.lng, 0, cam);
          const pSE = this.project(se.lat, se.lng, 0, cam);
          const pSW = this.project(sw.lat, sw.lng, 0, cam);

          if (!pNW.visible || !pNE.visible || !pSE.visible || !pSW.visible) continue;

          // Skip tiles completely outside viewport
          const minX = Math.min(pNW.x, pNE.x, pSE.x, pSW.x);
          const maxX = Math.max(pNW.x, pNE.x, pSE.x, pSW.x);
          const minY = Math.min(pNW.y, pNE.y, pSE.y, pSW.y);
          const maxY = Math.max(pNW.y, pNE.y, pSE.y, pSW.y);
          if (maxX < -40 || minX > this.width + 40 || maxY < -40 || minY > this.height + 40) continue;

          const iw = img.width || 256;
          const ih = img.height || 256;
          drawTexturedTriangle(ctx, img, 0, 0, iw, 0, iw, ih, pNW.x, pNW.y, pNE.x, pNE.y, pSE.x, pSE.y);
          drawTexturedTriangle(ctx, img, 0, 0, iw, ih, 0, ih, pNW.x, pNW.y, pSE.x, pSE.y, pSW.x, pSW.y);
        }
      }

      ctx.restore();
    }

    _drawRegionalAndLv19(ctx, cam) {
      const regAlpha = clamp((cam.z - 9.0) / 3.0, 0, 1);
      if (regAlpha <= 0.01) return;

      ctx.save();

      // Subtle architectural land block pattern at Lv.16+ (even if camera moves to another city!)
      if (cam.z >= 15.8) {
        this._drawProceduralCityGrid(ctx, cam);
      }

      // Soft Parks & Riverbanks
      REGIONAL_PARKS.forEach((park) => {
        this._drawGeoPolygon(ctx, park.poly, cam, 'rgba(217, 236, 211, 0.88)', 'rgba(196, 221, 189, 0.7)', 1);
      });

      // Kamo River
      this._drawGeoPolygon(ctx, KAMO_RIVER_POLY, cam, '#C6E3F6', '#ABD1EC', 1.4);

      // Subtle water shimmer ripples in Kamo River at Lv.17+
      if (cam.z >= 17.0) {
        ctx.save();
        ctx.strokeStyle = 'rgba(255, 255, 255, 0.45)';
        ctx.lineWidth = 1.4;
        ctx.lineCap = 'round';
        for (let i = 0; i < 9; i++) {
          const rLat = 35.0078 + i * 0.00024;
          const rLng = 135.77134 + (i % 2) * 0.00010;
          const a = this.project(rLat, rLng, 0, cam);
          const b = this.project(rLat - 0.00010, rLng - 0.00001, 0, cam);
          if (a.visible && b.visible) {
            ctx.beginPath();
            ctx.moveTo(a.x, a.y);
            ctx.lineTo(b.x, b.y);
            ctx.stroke();
          }
        }
        ctx.restore();
      }

      // Takasegawa Canal
      this._drawGeoPolyline(ctx, TAKASEGAWA_LINE, cam, Math.max(2.5, 4.2 / cam.mpp), '#C6E3F6', '#AAD0EB');

      // Streets & Arterials (clean white roads with soft casing per Constitution light map style)
      REGIONAL_ROADS.forEach((road) => {
        if (!road.major && cam.z < 15.2) return;
        const pxW = clamp(road.widthM / cam.mpp, road.major ? 2.4 : 1.4, road.major ? 46 : 24);
        this._drawGeoPolyline(ctx, road.pts, cam, pxW + 2.2, '#E2DFD6');
        this._drawGeoPolyline(ctx, road.pts, cam, pxW, road.major ? '#FFFFFF' : '#FAF9F5');
      });

      // Sanjo Ohashi Bridge Deck & Pedestrian Railings at Lv.17+
      if (cam.z >= 16.8) {
        const bridgePoly = [
          [135.77105, 35.00918], [135.77174, 35.00918],
          [135.77174, 35.00906], [135.77105, 35.00906],
        ];
        this._drawGeoPolygon(ctx, bridgePoly, cam, '#FFFFFF', '#D1CEC4', 1.6);
      }

      // Level 19 Crosswalk Stripes at Sanjo x Kiyamachi & Sanjo x Kawaramachi
      if (cam.z >= 18.2) {
        this._drawCrosswalk(ctx, cam, 135.77058, 35.00912);
        this._drawCrosswalk(ctx, cam, 135.76952, 35.00912);
      }

      // Level 19 CesiumJS-Style 2.5D Extruded Buildings (sorted back-to-front by camera depth!)
      if (cam.z >= 16.2) {
        const bAlpha = clamp((cam.z - 16.2) / 1.4, 0, 1);
        this._draw25DBuildings(ctx, cam, bAlpha);
      }

      // Level 19 Riverside Tree Canopies
      if (cam.z >= 17.2) {
        const tAlpha = clamp((cam.z - 17.2) / 1.0, 0, 1);
        ctx.save();
        ctx.globalAlpha = tAlpha;
        LV19_TREES.forEach(([lng, lat, rMeters]) => {
          const p = this.project(lat, lng, 2.5, cam);
          if (!p.visible || p.x < -30 || p.x > this.width + 30 || p.y < -30 || p.y > this.height + 30) return;
          const rPx = clamp((rMeters / cam.mpp) * p.scale, 2.5, 20);
          // Soft shadow
          ctx.fillStyle = 'rgba(42, 68, 42, 0.10)';
          ctx.beginPath();
          ctx.arc(p.x + 2.5, p.y + 3, rPx, 0, Math.PI * 2);
          ctx.fill();
          // Canopy
          ctx.fillStyle = '#CBE4C4';
          ctx.beginPath();
          ctx.arc(p.x, p.y, rPx, 0, Math.PI * 2);
          ctx.fill();
          ctx.fillStyle = '#DAEED4';
          ctx.beginPath();
          ctx.arc(p.x - rPx * 0.22, p.y - rPx * 0.22, rPx * 0.62, 0, Math.PI * 2);
          ctx.fill();
        });
        ctx.restore();
      }

      ctx.restore();
    }

    _drawProceduralCityGrid(ctx, cam) {
      // Subtle local street grid centered around camera so ANY Lv.19 spot on Earth looks rich
      const gridStepDeg = 0.00055; // ~60m city blocks
      const baseLat = Math.floor(this.camera.lat / gridStepDeg) * gridStepDeg;
      const baseLng = Math.floor(this.camera.lng / gridStepDeg) * gridStepDeg;

      ctx.save();
      ctx.strokeStyle = 'rgba(220, 217, 208, 0.55)';
      ctx.lineWidth = Math.max(1, 2.2 / cam.mpp * 0.35);

      for (let i = -4; i <= 4; i++) {
        const lat = baseLat + i * gridStepDeg;
        const a = this.project(lat, baseLng - 4 * gridStepDeg, 0, cam);
        const b = this.project(lat, baseLng + 4 * gridStepDeg, 0, cam);
        if (a.visible && b.visible) {
          ctx.beginPath();
          ctx.moveTo(a.x, a.y);
          ctx.lineTo(b.x, b.y);
          ctx.stroke();
        }
      }
      for (let j = -4; j <= 4; j++) {
        const lng = baseLng + j * gridStepDeg;
        const a = this.project(baseLat - 4 * gridStepDeg, lng, 0, cam);
        const b = this.project(baseLat + 4 * gridStepDeg, lng, 0, cam);
        if (a.visible && b.visible) {
          ctx.beginPath();
          ctx.moveTo(a.x, a.y);
          ctx.lineTo(b.x, b.y);
          ctx.stroke();
        }
      }
      ctx.restore();
    }

    _drawGeoPolyline(ctx, pts, cam, widthPx, strokeStyle, borderStyle = null) {
      ctx.save();
      ctx.lineCap = 'round';
      ctx.lineJoin = 'round';
      const minZ = cam.D * 0.14;

      const drawPass = (w, style) => {
        ctx.strokeStyle = style;
        ctx.lineWidth = w;
        ctx.beginPath();
        for (let i = 0; i < pts.length - 1; i++) {
          let a = this._toCamSpace(pts[i][1], pts[i][0], 0, cam);
          let b = this._toCamSpace(pts[i + 1][1], pts[i + 1][0], 0, cam);
          const aIn = a.zDepth >= minZ;
          const bIn = b.zDepth >= minZ;
          if (!aIn && !bIn) continue;
          if (!aIn) {
            const t = (minZ - a.zDepth) / (b.zDepth - a.zDepth);
            a = { xc: a.xc + (b.xc - a.xc) * t, yc: a.yc + (b.yc - a.yc) * t, zDepth: minZ };
          } else if (!bIn) {
            const t = (minZ - b.zDepth) / (a.zDepth - b.zDepth);
            b = { xc: b.xc + (a.xc - b.xc) * t, yc: b.yc + (a.yc - b.yc) * t, zDepth: minZ };
          }
          const pa = cam.f / a.zDepth;
          const pb = cam.f / b.zDepth;
          ctx.moveTo(cam.cx + a.xc * pa, cam.cy - a.yc * pa);
          ctx.lineTo(cam.cx + b.xc * pb, cam.cy - b.yc * pb);
        }
        ctx.stroke();
      };

      if (borderStyle) drawPass(widthPx + 2, borderStyle);
      drawPass(widthPx, strokeStyle);
      ctx.restore();
    }

    _drawCrosswalk(ctx, cam, lng, lat) {
      ctx.save();
      ctx.strokeStyle = 'rgba(220, 217, 209, 0.85)';
      ctx.lineWidth = Math.max(1.2, 0.9 / cam.mpp);
      for (let k = -2; k <= 2; k++) {
        const offsetLat = lat + k * 0.000018;
        const a = this.project(offsetLat, lng - 0.00003, 0, cam);
        const b = this.project(offsetLat, lng + 0.00003, 0, cam);
        if (a.visible && b.visible) {
          ctx.beginPath();
          ctx.moveTo(a.x, a.y);
          ctx.lineTo(b.x, b.y);
          ctx.stroke();
        }
      }
      ctx.restore();
    }

    _draw25DBuildings(ctx, cam, alpha) {
      // Project & depth-sort buildings (painter's algorithm back-to-front)
      const list = [];
      for (let i = 0; i < LV19_BUILDINGS.length; i++) {
        const b = LV19_BUILDINGS[i];
        const centerP = this.project(b.cLat, b.cLng, 0, cam);
        if (!centerP.visible) continue;
        if (centerP.x < -120 || centerP.x > this.width + 120 || centerP.y < -120 || centerP.y > this.height + 120) {
          continue;
        }
        list.push({ b, depth: centerP.depth });
      }
      list.sort((a, b) => b.depth - a.depth);

      ctx.save();
      ctx.globalAlpha = alpha;
      const isTilted = cam.effectivePitchDeg > 2;

      for (let i = 0; i < list.length; i++) {
        const b = list[i].b;
        const basePts = b.poly.map(([lng, lat]) => this.project(lat, lng, 0, cam));
        const roofPts = isTilted
          ? b.poly.map(([lng, lat]) => this.project(lat, lng, b.heightM, cam))
          : basePts;

        if (basePts.some((p) => !p.visible)) continue;

        // Ground ambient shadow
        ctx.fillStyle = 'rgba(23, 23, 23, 0.065)';
        ctx.beginPath();
        basePts.forEach((p, idx) => {
          const sx = p.x + 4;
          const sy = p.y + 4;
          if (idx === 0) ctx.moveTo(sx, sy);
          else ctx.lineTo(sx, sy);
        });
        ctx.closePath();
        ctx.fill();

        // Extruded 3D walls when camera has CesiumJS pitch
        if (isTilted) {
          for (let e = 0; e < 4; e++) {
            const next = (e + 1) % 4;
            const b0 = basePts[e];
            const b1 = basePts[next];
            const r1 = roofPts[next];
            const r0 = roofPts[e];
            // Only draw visible front walls via 2D winding
            const cross = (b1.x - b0.x) * (r0.y - b0.y) - (b1.y - b0.y) * (r0.x - b0.x);
            if (cross > 0) continue;

            ctx.fillStyle = e % 2 === 0 ? '#E8E5DC' : '#DDD9CE';
            ctx.beginPath();
            ctx.moveTo(b0.x, b0.y);
            ctx.lineTo(b1.x, b1.y);
            ctx.lineTo(r1.x, r1.y);
            ctx.lineTo(r0.x, r0.y);
            ctx.closePath();
            ctx.fill();
            ctx.strokeStyle = 'rgba(185, 181, 170, 0.55)';
            ctx.lineWidth = 0.7;
            ctx.stroke();
          }
        }

        // Crisp light rooftop
        ctx.fillStyle = b.tone === 0 ? '#FFFFFF' : '#FAF9F4';
        ctx.beginPath();
        roofPts.forEach((p, idx) => {
          if (idx === 0) ctx.moveTo(p.x, p.y);
          else ctx.lineTo(p.x, p.y);
        });
        ctx.closePath();
        ctx.fill();
        ctx.strokeStyle = '#DBD7CC';
        ctx.lineWidth = 1;
        ctx.stroke();
      }

      ctx.restore();
    }

    _drawLabels(ctx, cam) {
      ctx.save();
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.lineJoin = 'round';

      MAP_LABELS.forEach((lbl) => {
        if (cam.z < lbl.minZ || cam.z > lbl.maxZ) return;
        const p = this.project(lbl.lat, lbl.lng, 0, cam);
        const minFront = lbl.minFront ?? 0.12;
        if (!p.visible || p.frontness < minFront) return;
        if (p.x < 28 || p.x > this.width - 28 || p.y < 64 || p.y > this.height - 96) return;

        ctx.font = `${lbl.bold ? 600 : 500} ${lbl.size}px -apple-system, "PingFang SC", sans-serif`;
        ctx.strokeStyle = 'rgba(255, 255, 255, 0.88)';
        ctx.lineWidth = 3.2;
        ctx.strokeText(lbl.text, p.x, p.y);
        ctx.fillStyle = lbl.color;
        ctx.fillText(lbl.text, p.x, p.y);
      });

      ctx.restore();
    }

    _drawPhotoGroundAnchors(ctx, cam, globeBlend) {
      if (!this.photos || this.photos.length === 0) return;
      ctx.save();

      this.photos.forEach((ph) => {
        if (!ph.location || !Number.isFinite(ph.location.lat)) return;
        const pGround = this.project(ph.location.lat, ph.location.lng, 0, cam);
        if (!pGround.visible) return;
        if (pGround.x < -60 || pGround.x > this.width + 60 || pGround.y < -60 || pGround.y > this.height + 60) return;

        const isSel = this.selectedPhotoIds.has(ph.id);

        // Soft glowing ground ring at exact coordinate on the globe / Lv.19 street
        if (globeBlend > 0.25) {
          ctx.beginPath();
          ctx.arc(pGround.x, pGround.y, isSel ? 18 : 13, 0, Math.PI * 2);
          ctx.fillStyle = 'rgba(244, 217, 44, 0.22)';
          ctx.fill();
        }

        // Exact ground pin dot + crisp vertical CesiumJS billboard stem
        ctx.beginPath();
        ctx.arc(pGround.x, pGround.y, isSel ? 5.2 : 4.0, 0, Math.PI * 2);
        ctx.fillStyle = '#FFFFFF';
        ctx.fill();
        ctx.lineWidth = 2.2;
        ctx.strokeStyle = '#F4D92C';
        ctx.stroke();

        // Vertical stem lifting the photo marker slightly off ground for 3D depth
        const stemH = isSel ? 26 : 18;
        ctx.beginPath();
        ctx.moveTo(pGround.x, pGround.y - 3);
        ctx.lineTo(pGround.x, pGround.y - stemH);
        ctx.strokeStyle = isSel ? '#F4D92C' : 'rgba(23, 23, 23, 0.34)';
        ctx.lineWidth = isSel ? 2.4 : 1.6;
        ctx.stroke();
      });

      ctx.restore();
    }

    destroy() {
      this._destroyed = true;
      if (this._rafId) cancelAnimationFrame(this._rafId);
      if (this.interactive && this.canvas) {
        this.canvas.removeEventListener('pointerdown', this._onPointerDown);
        this.canvas.removeEventListener('pointermove', this._onPointerMove);
        this.canvas.removeEventListener('pointerup', this._onPointerUp);
        this.canvas.removeEventListener('pointercancel', this._onPointerUp);
        this.canvas.removeEventListener('wheel', this._onWheel);
        this.canvas.removeEventListener('contextmenu', this._onContextMenu);
      }
    }
  }

  global.DailyGalleryGlobe = {
    CesiumStyleGlobe,
    MIN_ZOOM,
    MAX_ZOOM,
    GLOBE_PRESET_ZOOM,
    DEFAULT_REGIONAL_ZOOM,
    haversineMeters,
  };
})(window);
