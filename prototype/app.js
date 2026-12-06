/* ==========================================================================
   Daily Gallery — Interactive Prototype Controller
   Implements:
   - Spec 001 (Timeline, Full-Screen 3D Globe/Lv.19 Map, 24h/168h Share, Spaces)
   - Spec 002 (No-Email Registration + Email/Password Login, Recovery & Privacy)
   - Spec 003 (Profile Page: Read-Only Info, Local Sign-Out, App Software Info)
   ========================================================================== */

(function () {
  const {
    HOUR_MS,
    APP_INFO,
    USERS,
    DEVICE_ALBUMS,
    DEVICE_LIBRARY,
    MAP_LANDMARKS,
    DEFAULT_GLOBE_REGION,
    createInitialState,
  } = window.DailyGalleryData;

  const {
    CesiumStyleGlobe,
    DEFAULT_REGIONAL_ZOOM,
    haversineMeters,
  } = window.DailyGalleryGlobe;

  const V = window.RegistrationValidator;

  let state = createInitialState();

  // Ephemeral UI state (CesiumJS-like 3D Globe camera, defaults to Level 19 regional map)
  const mapCamera = {
    lat: DEFAULT_GLOBE_REGION.lat,
    lng: DEFAULT_GLOBE_REGION.lng,
    zoom: DEFAULT_GLOBE_REGION.zoom, // 19.0 default regional level
    pitch: DEFAULT_GLOBE_REGION.pitch,
    heading: DEFAULT_GLOBE_REGION.heading,
    selectedClusterKey: null,
  };

  let activeGlobe = null;
  let activePickerGlobe = null;

  // In-memory only auth form states; cleared immediately on screen leave/sign-out (Spec 002 FR-013)
  let loginEphemeral = null;
  let registerEphemeral = null;
  // Return target when opening "我的" from Timeline, Map, or Space Selector (Spec 003 FR-001)
  let profileReturnContext = null;
  let signingOutInFlight = false;
  let profileRetryTimerId = null;

  const screenRoot = document.getElementById('screen-root');
  const sheetPortal = document.getElementById('sheet-portal');
  const toastContainer = document.getElementById('toast-container');
  const appFrame = document.getElementById('app-frame');

  /* ------------------------------------------------------------------------
     Icons (Clean near-black line icons per Constitution VI)
     ------------------------------------------------------------------------ */
  const ICONS = {
    chevronDown: `<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="m6 9 6 6 6-6"/></svg>`,
    sliders: `<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><line x1="4" y1="6" x2="20" y2="6"/><circle cx="9" cy="6" r="2.2" fill="#FFFFFF"/><line x1="4" y1="12" x2="20" y2="12"/><circle cx="15" cy="12" r="2.2" fill="#FFFFFF"/><line x1="4" y1="18" x2="20" y2="18"/><circle cx="10" cy="18" r="2.2" fill="#FFFFFF"/></svg>`,
    map: `<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><polygon points="3 6 9 3 15 6 21 3 21 18 15 21 9 18 3 21"/><line x1="9" y1="3" x2="9" y2="18"/><line x1="15" y1="6" x2="15" y2="21"/></svg>`,
    globe: `<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="9.5"/><path d="M2.8 12h18.4"/><path d="M12 2.5a14.5 14.5 0 0 1 0 19"/><path d="M12 2.5a14.5 14.5 0 0 0 0 19"/></svg>`,
    timeline: `<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="4" width="18" height="16" rx="4"/><line x1="3" y1="10" x2="21" y2="10"/><line x1="8" y1="15" x2="13" y2="15"/></svg>`,
    plus: `<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round"><line x1="12" y1="5" x2="12" y2="19"/><line x1="5" y1="12" x2="19" y2="12"/></svg>`,
    pin: `<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"><path d="M12 21s-6.5-5.3-6.5-11a6.5 6.5 0 1 1 13 0c0 5.7-6.5 11-6.5 11Z"/><circle cx="12" cy="10" r="2.2"/></svg>`,
    clock: `<svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"><circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/></svg>`,
    close: `<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"><line x1="18" y1="6" x2="6" y2="18"/><line x1="6" y1="6" x2="18" y2="18"/></svg>`,
    users: `<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/><path d="M22 21v-2a4 4 0 0 0-3-3.87"/><path d="M16 3.13a4 4 0 0 1 0 7.75"/></svg>`,
    fit: `<svg width="19" height="19" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><polyline points="15 3 21 3 21 9"/><polyline points="9 21 3 21 3 15"/><line x1="21" y1="3" x2="14" y2="10"/><line x1="3" y1="21" x2="10" y2="14"/></svg>`,
    eye: `<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M2 12s3.8-7 10-7 10 7 10 7-3.8 7-10 7-10-7-10-7Z"/><circle cx="12" cy="12" r="3"/></svg>`,
    eyeOff: `<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M9.9 4.2A10.9 10.9 0 0 1 12 4c6.2 0 10 8 10 8a17.7 17.7 0 0 1-3.3 4.3"/><path d="M6.6 6.6A17.2 17.2 0 0 0 2 12s3.8 8 10 8a10.4 10.4 0 0 0 5.4-1.5"/><line x1="2" y1="2" x2="22" y2="22"/></svg>`,
    alert: `<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="10"/><line x1="12" y1="8" x2="12" y2="12"/><line x1="12" y1="16" x2="12.01" y2="16"/></svg>`,
    check: `<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"><polyline points="20 6 9 17 4 12"/></svg>`,
    shuffle: `<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><polyline points="16 3 21 3 21 8"/><line x1="4" y1="20" x2="21" y2="3"/><polyline points="21 16 21 21 16 21"/><line x1="15" y1="15" x2="21" y2="21"/><line x1="4" y1="4" x2="9" y2="9"/></svg>`,
    camera: `<svg width="26" height="26" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M23 19a2 2 0 0 1-2 2H3a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h4l2-3h6l2 3h4a2 2 0 0 1 2 2z"/><circle cx="12" cy="13" r="4"/></svg>`,
    copy: `<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="9" y="9" width="13" height="13" rx="2"/><path d="M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1"/></svg>`,
    refresh: `<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><polyline points="23 4 23 10 17 10"/><path d="M20.5 15a9 9 0 1 1-2.2-9.5L23 10"/></svg>`,
    back: `<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="m15 18-6-6 6-6"/></svg>`,
    minus: `<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round"><line x1="5" y1="12" x2="19" y2="12"/></svg>`,
    user: `<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="8" r="4"/><path d="M4.5 20.5a7.5 7.5 0 0 1 15 0"/></svg>`,
    logOut: `<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4"/><polyline points="16 17 21 12 16 7"/><line x1="21" y1="12" x2="9" y2="12"/></svg>`,
    chevronRight: `<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="m9 18 6-6-6-6"/></svg>`,
    checkCircle: `<svg width="28" height="28" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="9.5"/><polyline points="8.5 12.5 11 15 16 9.5"/></svg>`,
    info: `<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="9.5"/><line x1="12" y1="16" x2="12" y2="12"/><line x1="12" y1="8" x2="12.01" y2="8"/></svg>`,
  };

  /* ------------------------------------------------------------------------
     Domain Helpers (Strict Spec Rules)
     ------------------------------------------------------------------------ */

  function escapeHtml(str) {
    return String(str ?? '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  function getInitialFromName(name) {
    const graphemes = V.splitGraphemes(String(name || '').trim());
    if (!graphemes.length) return '我';
    const first = graphemes[0];
    return /^[a-z]$/.test(first) ? first.toUpperCase() : first;
  }

  function getCurrentUser() {
    if (!state.auth.loggedIn || !state.auth.currentUserId) return null;
    return state.accounts.find((a) => a.id === state.auth.currentUserId) || null;
  }

  function getUserById(id) {
    const fromAccounts = state.accounts.find((a) => a.id === id);
    if (fromAccounts) return fromAccounts;
    return Object.values(USERS).find((u) => u.id === id) || {
      id,
      name: '新成员',
      initial: '新',
      email: '',
      avatarClass: 'alt-2',
    };
  }

  function getAccessibleSpaces() {
    const user = getCurrentUser();
    if (!user) return [];
    return state.spaces.filter((sp) => sp.members.includes(user.id));
  }

  function getActiveSpace() {
    const accessible = getAccessibleSpaces();
    let sp = accessible.find((s) => s.id === state.activeSpaceId);
    if (!sp && accessible.length > 0) {
      sp = accessible[0];
      state.activeSpaceId = sp.id;
    }
    return sp || null;
  }

  function getUserSettings(space, userId) {
    if (!space) return null;
    if (!space.sharingSettings[userId]) {
      space.sharingSettings[userId] = {
        mode: 'manual',
        paused: false,
        autoConsented: false,
        autoLocation: false,
        selectedAlbumIds: [],
        lastPublishedAt: null,
        lastContentDigest: null,
        lastError: null,
      };
    }
    return space.sharingSettings[userId];
  }

  // Rolling 168h valid photos (shared single source of truth for Timeline & Map)
  function getValidPhotos(space) {
    if (!space || state.simEmptySpace) return [];
    return space.photos
      .filter((p) => p.expiresAt > state.now)
      .sort((a, b) => b.publishedAt - a.publishedAt);
  }

  function getMapPhotos(space) {
    return getValidPhotos(space).filter(
      (p) => p.location && Number.isFinite(p.location.lat) && Number.isFinite(p.location.lng)
    );
  }

  function isShareEligible(settings) {
    if (!settings) return false;
    if (settings.lastPublishedAt === null) return true;
    return state.now - settings.lastPublishedAt >= 24 * HOUR_MS;
  }

  function getNextShareAt(settings) {
    if (!settings || settings.lastPublishedAt === null) return state.now;
    return settings.lastPublishedAt + 24 * HOUR_MS;
  }

  function formatDateTime(ts) {
    const d = new Date(ts);
    const m = String(d.getMonth() + 1).padStart(2, '0');
    const day = String(d.getDate()).padStart(2, '0');
    const hh = String(d.getHours()).padStart(2, '0');
    const mm = String(d.getMinutes()).padStart(2, '0');
    return `${m}/${day} ${hh}:${mm}`;
  }

  function formatFullClock(ts) {
    const d = new Date(ts);
    const y = d.getFullYear();
    const m = String(d.getMonth() + 1).padStart(2, '0');
    const day = String(d.getDate()).padStart(2, '0');
    const hh = String(d.getHours()).padStart(2, '0');
    const mm = String(d.getMinutes()).padStart(2, '0');
    return `${y}-${m}-${day} ${hh}:${mm}`;
  }

  function formatDuration(ms) {
    if (ms <= 0) return '现在';
    const totalMins = Math.ceil(ms / 60000);
    const days = Math.floor(totalMins / (60 * 24));
    const hours = Math.floor((totalMins % (60 * 24)) / 60);
    const mins = totalMins % 60;
    if (days > 0) return `${days}天 ${hours}小时`;
    if (hours > 0) return `${hours}小时${mins > 0 ? ` ${mins}分` : ''}`;
    return `${mins}分钟`;
  }

  function getDayBucketLabel(publishedAt) {
    const diffHours = (state.now - publishedAt) / HOUR_MS;
    if (diffHours < 24) return '24 小时内';
    const days = Math.floor(diffHours / 24);
    if (days === 1) return '昨天 · 1 天前';
    return `${days} 天前`;
  }

  function getDeduplicatedAutoCandidates(selectedAlbumIds) {
    const idSet = new Set();
    selectedAlbumIds.forEach((aid) => {
      const alb = DEVICE_ALBUMS.find((a) => a.id === aid);
      if (alb && alb.status !== 'unavailable') {
        alb.photoIds.forEach((pid) => idSet.add(pid));
      }
    });
    return Array.from(idSet)
      .map((pid) => DEVICE_LIBRARY.find((item) => item.id === pid))
      .filter(Boolean);
  }

  let activeToastTimer = null;

  function showToast(message) {
    if (activeToastTimer) {
      clearTimeout(activeToastTimer);
      activeToastTimer = null;
    }
    toastContainer.innerHTML = '';
    const el = document.createElement('div');
    el.className = 'toast';
    el.textContent = message;
    toastContainer.appendChild(el);
    activeToastTimer = setTimeout(() => {
      el.style.opacity = '0';
      el.style.transition = 'opacity 0.2s ease';
      setTimeout(() => el.remove(), 220);
      activeToastTimer = null;
    }, 2400);
  }

  function destroyActiveGlobe() {
    if (activeGlobe) {
      activeGlobe.destroy();
      activeGlobe = null;
    }
  }

  function destroyPickerGlobe() {
    if (activePickerGlobe) {
      activePickerGlobe.destroy();
      activePickerGlobe = null;
    }
  }

  function closeSheet() {
    destroyPickerGlobe();
    sheetPortal.classList.add('hidden');
    sheetPortal.classList.remove('centered');
    sheetPortal.innerHTML = '';
  }

  function openSheet(html, options = {}) {
    destroyPickerGlobe();
    sheetPortal.classList.remove('hidden');
    sheetPortal.classList.toggle('centered', Boolean(options.centered));
    sheetPortal.innerHTML = html;
    // Backdrop close
    sheetPortal.onclick = (e) => {
      if (e.target === sheetPortal) closeSheet();
    };
  }

  /* ------------------------------------------------------------------------
     Auto Share Execution (Respects 24h Quota, Offline, Pause, Dedupe, Location)
     ------------------------------------------------------------------------ */

  function triggerAutoShare(space, userId, reasonLabel) {
    const settings = getUserSettings(space, userId);
    if (!settings || settings.mode !== 'auto') return false;
    if (settings.paused) {
      showToast('自动分享已暂停，不会自动抽图');
      return false;
    }
    if (!isShareEligible(settings)) {
      const left = formatDuration(getNextShareAt(settings) - state.now);
      showToast(`24 小时名额冷却中，${left}后可再次分享`);
      return false;
    }
    if (state.simOffline) {
      state.pendingAutoOfflineMissed = true;
      settings.lastError = '手机离线或后台受限，等待网络恢复后将自动补发 1 张（不补发多轮）';
      showToast('当前离线：已记录待恢复任务，联网后仅补发 1 张');
      render();
      return false;
    }

    const candidates = getDeduplicatedAutoCandidates(settings.selectedAlbumIds);
    if (candidates.length === 0) {
      settings.lastError = '所选相簿中暂无已授权的可读静态图片，请重新选择或恢复相簿权限';
      showToast('无可读候选图片，请检查相簿授权');
      render();
      return false;
    }

    // Exclude last published photo digest when >1 candidate exists (FR-006)
    let pool = candidates;
    if (candidates.length > 1 && settings.lastContentDigest) {
      const filtered = candidates.filter((c) => c.digest !== settings.lastContentDigest);
      if (filtered.length > 0) pool = filtered;
    }
    const picked = pool[Math.floor(Math.random() * pool.length)];

    // Respect autoLocation opt-in (FR-018: default OFF -> zero location attached)
    const attachedLocation = settings.autoLocation && picked.exifLocation
      ? { ...picked.exifLocation, source: 'exif' }
      : null;

    const newPhoto = {
      id: `ph_${Date.now()}_${Math.random().toString(36).slice(2, 6)}`,
      spaceId: space.id,
      authorId: userId,
      mode: 'auto',
      src: picked.src,
      caption: picked.caption,
      publishedAt: state.now,
      expiresAt: state.now + 168 * HOUR_MS,
      location: attachedLocation,
    };

    space.photos.unshift(newPhoto);
    settings.lastPublishedAt = state.now;
    settings.lastContentDigest = picked.digest;
    settings.lastError = null;
    state.pendingAutoOfflineMissed = false;
    state.simEmptySpace = false;
    syncInspectorUI();

    showToast(
      `${reasonLabel || '自动随机分享成功'}（保留 7 天${attachedLocation ? ' · 已同步拍摄位置' : ' · 未共享位置'}）`
    );
    render();
    return true;
  }

  /* ------------------------------------------------------------------------
     Navigation, Auth Guard & Profile Return Context (Spec 002 & Spec 003)
     ------------------------------------------------------------------------ */

  function isProtectedView(view) {
    return view === 'timeline' || view === 'map' || view === 'profile';
  }

  function clearEphemeralAuthSecrets() {
    loginEphemeral = null;
    registerEphemeral = null;
  }

  function clearProfileRetryTimer() {
    if (profileRetryTimerId) {
      clearTimeout(profileRetryTimerId);
      profileRetryTimerId = null;
    }
  }

  function navigateTo(view, options = {}) {
    // Leaving login or register screen MUST wipe passwords from memory (Spec 002 FR-013)
    if (state.currentView === 'login' && view !== 'login') {
      loginEphemeral = null;
    }
    if (state.currentView === 'register' && view !== 'register') {
      registerEphemeral = null;
    }
    if (state.currentView === 'profile' && view !== 'profile') {
      clearProfileRetryTimer();
    }
    if (state.currentView === 'map' && view !== 'map') {
      if (activeGlobe) {
        mapCamera.lat = activeGlobe.camera.lat;
        mapCamera.lng = activeGlobe.camera.lng;
        mapCamera.zoom = activeGlobe.camera.zoom;
        mapCamera.pitch = activeGlobe.camera.pitch;
        mapCamera.heading = activeGlobe.camera.heading;
      }
      destroyActiveGlobe();
    }

    // Spec 003 US1-4 & FR-002 & FR-005: Unauthenticated access to protected pages redirects to login
    if (!state.auth.loggedIn && isProtectedView(view)) {
      closeSheet();
      state.currentView = 'login';
      if (!options.silentGuard) {
        const label = view === 'profile' ? '「我的」页面' : '空间内容';
        showToast(`未登录状态无法访问${label}，请先登录`);
      }
      syncInspectorUI();
      render();
      return;
    }

    closeSheet();
    state.currentView = view;
    syncInspectorUI();
    render();
  }

  function openProfileFrom(source) {
    if (!state.auth.loggedIn) {
      navigateTo('profile');
      return;
    }
    const scrollEl = screenRoot.querySelector('.timeline-scroll');
    const prevView = source && source.view ? source.view : (state.currentView === 'map' ? 'map' : 'timeline');
    if (state.currentView === 'map' && activeGlobe) {
      mapCamera.lat = activeGlobe.camera.lat;
      mapCamera.lng = activeGlobe.camera.lng;
      mapCamera.zoom = activeGlobe.camera.zoom;
      mapCamera.pitch = activeGlobe.camera.pitch;
      mapCamera.heading = activeGlobe.camera.heading;
    }
    profileReturnContext = {
      view: prevView,
      spaceId: state.activeSpaceId,
      reopenSpaces: Boolean(source && source.reopenSpaces),
      timelineScrollTop: scrollEl ? scrollEl.scrollTop : 0,
      mapCameraSnapshot: { ...mapCamera },
    };
    navigateTo('profile');
  }

  function closeProfile() {
    if (!state.auth.loggedIn) {
      profileReturnContext = null;
      navigateTo('login', { silentGuard: true });
      return;
    }
    const ctx = profileReturnContext;
    profileReturnContext = null;
    if (!ctx) {
      navigateTo('timeline');
      return;
    }
    if (ctx.spaceId && getAccessibleSpaces().some((s) => s.id === ctx.spaceId)) {
      state.activeSpaceId = ctx.spaceId;
    }
    if (ctx.view === 'map' && ctx.mapCameraSnapshot) {
      Object.assign(mapCamera, ctx.mapCameraSnapshot);
    }
    const targetView = ctx.view === 'map' ? 'map' : 'timeline';
    navigateTo(targetView);
    if (targetView === 'timeline' && ctx.timelineScrollTop > 0) {
      const scrollEl = screenRoot.querySelector('.timeline-scroll');
      if (scrollEl) scrollEl.scrollTop = ctx.timelineScrollTop;
    }
    if (ctx.reopenSpaces) {
      openSpaceSheet();
    }
  }

  function performLocalSignOut() {
    if (signingOutInFlight) return;
    signingOutInFlight = true;

    // Invalidate all in-flight async loads & pending share retries immediately (Spec 003 FR-005)
    state.auth.sessionGeneration += 1;
    clearProfileRetryTimer();
    clearEphemeralAuthSecrets();

    // Clear current device session & local private view state (keep accounts, spaces, photos & other devices per FR-006)
    state.auth.loggedIn = false;
    state.auth.currentUserId = null;
    state.pendingAutoOfflineMissed = false;
    profileReturnContext = null;
    mapCamera.selectedClusterKey = null;

    destroyActiveGlobe();
    closeSheet();
    state.currentView = 'login';
    signingOutInFlight = false;
    syncInspectorUI();
    render();
    showToast(
      state.simOffline
        ? '已离线退出当前设备，本机资料与私有照片访问状态已清除'
        : '已退出当前设备登录，其他设备与既有空间数据不受影响'
    );
  }

  function completeSignInForAccount(account) {
    clearEphemeralAuthSecrets();
    state.auth.sessionGeneration += 1;
    state.auth.loggedIn = true;
    state.auth.currentUserId = account.id;
    state.auth.loginEmail = account.email;
    state.activeRole = account.roleKey || 'custom';
    profileReturnContext = null;
    mapCamera.selectedClusterKey = null;

    const accessible = getAccessibleSpaces();
    state.activeSpaceId = accessible.length > 0 ? accessible[0].id : null;
    if (accessible.length > 0) {
      resetCameraToSpaceLv19(accessible[0]);
    }
    syncInspectorUI();
    navigateTo('timeline');
    showToast(`欢迎回来，${account.name}`);
  }

  /* ------------------------------------------------------------------------
     View 1: Login Screen (Spec 002 FR-001, FR-009, FR-012, FR-013, FR-014)
     Email + Password ONLY (replaces legacy Email OTP Login)
     ------------------------------------------------------------------------ */

  function initLoginState() {
    if (!loginEphemeral) {
      loginEphemeral = {
        email: state.auth.loginEmail || '',
        password: '', // Always empty on enter / after leaving / after sign-out (FR-013)
        showPwd: false,
        touched: { email: false, password: false },
        submitting: false,
        bannerError: '',
      };
    }
  }

  function renderLoginScreen() {
    initLoginState();
    const f = loginEphemeral;

    screenRoot.innerHTML = `
      <div class="auth-screen">
        <div class="auth-top-bar">
          <div class="auth-brand-mark">
            <span class="brand-dot"></span>
            <span>${escapeHtml(APP_INFO.name)}</span>
          </div>
          ${state.auth.loggedIn ? `
            <button type="button" class="btn-ghost" id="btn-back-app" style="min-height:40px;padding:6px 12px;font-size:13px;">返回应用</button>
          ` : `
            <span class="spec-badge">邮箱密码登录</span>
          `}
        </div>

        <div class="auth-hero">
          <h1 class="screen-title">欢迎回来</h1>
          <p class="screen-subtitle">使用注册邮箱与密码登录，与亲友在私人空间分享每日一张照片。</p>
        </div>

        <div id="login-banner" class="banner-box error ${f.bannerError ? '' : 'hidden'}" style="margin-bottom:16px;" role="alert">
          ${ICONS.alert}
          <span>${escapeHtml(f.bannerError)}</span>
        </div>

        <form id="login-form" class="form-stack" novalidate>
          <!-- Email -->
          <div class="field-group">
            <div class="field-label-row">
              <label class="field-label" for="login-email">邮箱 *</label>
            </div>
            <div class="input-shell" id="shell-login-email">
              <input
                id="login-email"
                type="email"
                inputmode="email"
                autocomplete="email"
                placeholder="name@example.com"
                value="${escapeHtml(f.email)}"
                aria-required="true"
                aria-describedby="err-login-email"
              />
            </div>
            <p class="field-error hidden" id="err-login-email" role="alert">${ICONS.alert}<span></span></p>
          </div>

          <!-- Password -->
          <div class="field-group">
            <div class="field-label-row">
              <label class="field-label" for="login-password">密码 *</label>
            </div>
            <div class="input-shell with-toggle" id="shell-login-password">
              <input
                id="login-password"
                type="${f.showPwd ? 'text' : 'password'}"
                autocomplete="current-password"
                placeholder="请输入登录密码"
                value="${escapeHtml(f.password)}"
                aria-required="true"
                aria-describedby="err-login-password"
              />
              <button
                type="button"
                class="pw-toggle-btn"
                id="toggle-login-pwd"
                aria-label="${f.showPwd ? '隐藏密码' : '显示密码'}"
                aria-pressed="${f.showPwd ? 'true' : 'false'}"
              >${f.showPwd ? ICONS.eyeOff : ICONS.eye}</button>
            </div>
            <p class="field-error hidden" id="err-login-password" role="alert">${ICONS.alert}<span></span></p>
          </div>

          <button type="submit" class="btn-primary" id="btn-login-submit" ${f.submitting ? 'disabled' : ''}>
            ${f.submitting ? '正在登录…' : '登录'}
          </button>

          <button type="button" class="btn-secondary" id="btn-goto-register">创建新账户</button>
        </form>

        <!-- Prototype quick-fill helper for verifying different accounts (still submits real email+password) -->
        <section class="auth-demo-card" aria-label="原型体验账号快捷填入">
          <div class="auth-demo-head">
            <span>原型演示账号（一键填入后点登录）</span>
          </div>
          <div class="auth-demo-chips">
            <button type="button" class="chip-btn" data-demo-login="u_linxia">林夏 · 创建者</button>
            <button type="button" class="chip-btn" data-demo-login="u_chenyu">陈屿 · 成员</button>
            <button type="button" class="chip-btn" data-demo-login="u_existing">林栖 · 无空间账号</button>
          </div>
        </section>
      </div>
    `;

    const emailInput = document.getElementById('login-email');
    const pwdInput = document.getElementById('login-password');
    const bannerEl = document.getElementById('login-banner');

    function showBanner(msg) {
      f.bannerError = msg || '';
      if (f.bannerError) {
        bannerEl.querySelector('span').textContent = f.bannerError;
        bannerEl.classList.remove('hidden');
      } else {
        bannerEl.classList.add('hidden');
      }
    }

    function updateLoginField(fieldKey) {
      const res = fieldKey === 'email'
        ? V.validateEmail(f.email)
        : V.validateLoginPassword(f.password);
      const shell = document.getElementById(`shell-login-${fieldKey}`);
      const errEl = document.getElementById(`err-login-${fieldKey}`);
      const inputEl = fieldKey === 'email' ? emailInput : pwdInput;
      if (f.touched[fieldKey] && !res.valid) {
        shell.classList.add('has-error');
        inputEl.setAttribute('aria-invalid', 'true');
        errEl.querySelector('span').textContent = res.message;
        errEl.classList.remove('hidden');
      } else {
        shell.classList.remove('has-error');
        inputEl.setAttribute('aria-invalid', 'false');
        errEl.classList.add('hidden');
      }
      return res;
    }

    if (f.touched.email) updateLoginField('email');
    if (f.touched.password) updateLoginField('password');

    emailInput.addEventListener('input', (e) => {
      f.email = e.target.value;
      state.auth.loginEmail = e.target.value;
      showBanner('');
      if (f.touched.email) updateLoginField('email');
    });

    emailInput.addEventListener('blur', () => {
      f.touched.email = true;
      updateLoginField('email');
    });

    pwdInput.addEventListener('input', (e) => {
      f.password = e.target.value; // Never trimmed or persisted (FR-009, FR-013)
      showBanner('');
      if (f.touched.password) updateLoginField('password');
    });

    pwdInput.addEventListener('blur', () => {
      f.touched.password = true;
      updateLoginField('password');
    });

    document.getElementById('toggle-login-pwd').addEventListener('click', () => {
      f.showPwd = !f.showPwd;
      pwdInput.type = f.showPwd ? 'text' : 'password';
      const btn = document.getElementById('toggle-login-pwd');
      btn.innerHTML = f.showPwd ? ICONS.eyeOff : ICONS.eye;
      btn.setAttribute('aria-label', f.showPwd ? '隐藏密码' : '显示密码');
      btn.setAttribute('aria-pressed', f.showPwd ? 'true' : 'false');
    });

    document.getElementById('login-form').addEventListener('submit', (e) => {
      e.preventDefault();
      if (f.submitting) return;

      f.touched.email = true;
      f.touched.password = true;
      const emailRes = updateLoginField('email');
      const pwdRes = updateLoginField('password');

      if (!emailRes.valid) {
        emailInput.focus();
        return;
      }
      if (!pwdRes.valid) {
        pwdInput.focus();
        return;
      }

      // Network failure (Spec 002 US1-6, FR-012)
      if (state.simOffline) {
        showBanner('网络连接失败，请检查网络后重试。');
        return;
      }

      f.submitting = true;
      showBanner('');
      const submitBtn = document.getElementById('btn-login-submit');
      submitBtn.disabled = true;
      submitBtn.textContent = '正在登录…';

      const submitGen = state.auth.sessionGeneration;
      const normalizedEmail = emailRes.normalized;
      const rawPassword = f.password;

      setTimeout(() => {
        if (state.currentView !== 'login' || submitGen !== state.auth.sessionGeneration) return;
        f.submitting = false;

        // FR-009: Match normalized email (case-insensitive, keeping dots & +) and verbatim password
        const matched = state.accounts.find(
          (acc) => acc.email === normalizedEmail && acc.profileComplete && acc.password === rawPassword
        );

        if (!matched) {
          // Unified error message for wrong password & non-existent email (FR-009, US1-5)
          showBanner('邮箱或密码不正确');
          submitBtn.disabled = false;
          submitBtn.textContent = '登录';
          return;
        }

        completeSignInForAccount(matched);
      }, 360);
    });

    document.getElementById('btn-goto-register').addEventListener('click', () => {
      navigateTo('register');
    });

    const backAppBtn = document.getElementById('btn-back-app');
    if (backAppBtn) {
      backAppBtn.addEventListener('click', () => navigateTo('timeline'));
    }

    screenRoot.querySelectorAll('[data-demo-login]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const acc = state.accounts.find((a) => a.id === btn.dataset.demoLogin);
        if (!acc) return;
        f.email = acc.email;
        f.password = acc.password;
        f.touched.email = true;
        f.touched.password = true;
        state.auth.loginEmail = acc.email;
        emailInput.value = acc.email;
        pwdInput.value = acc.password;
        updateLoginField('email');
        updateLoginField('password');
        showBanner('');
        showToast(`已填入 ${acc.name} 的演示邮箱与密码，点击「登录」验证`);
      });
    });
  }

  /* ------------------------------------------------------------------------
     View 2: Register Screen (Spec 002 FR-001–FR-014 — Zero Verification Email)
     ------------------------------------------------------------------------ */

  function initRegisterState() {
    if (!registerEphemeral) {
      const pending = state.auth.pendingRegistration;
      registerEphemeral = {
        email: (pending && pending.email) || state.auth.registerDraft.email || '',
        username: (pending && pending.username) || state.auth.registerDraft.username || '',
        password: '', // Always empty on enter / return (FR-012, FR-013)
        confirm: '',
        showPwd: false,
        showConfirm: false,
        touched: { email: false, username: false, password: false, confirm: false },
        submitting: false,
        bannerType: pending ? 'warning' : 'error',
        bannerMessage: pending
          ? (pending.status === 'profile_incomplete'
            ? '账户身份已创建，但用户名资料尚未保存完成。请点击下方「重试补全资料」，原密码将保持不变。'
            : '上次提交超时且结果未知。请重新输入密码与确认密码后重试，以继续本次未完成的注册。')
          : '',
      };
    }
  }

  function renderRegisterScreen() {
    initRegisterState();
    const f = registerEphemeral;
    const pending = state.auth.pendingRegistration;
    const isProfileRecovery = Boolean(pending && pending.status === 'profile_incomplete');

    screenRoot.innerHTML = `
      <div class="auth-screen">
        <div class="auth-top-bar">
          <button type="button" class="icon-circle-btn subtle" id="btn-reg-back" aria-label="返回登录">${ICONS.back}</button>
          <span class="auth-brand-mark">创建账户</span>
          <div style="width:48px;"></div>
        </div>

        <div class="auth-hero" style="margin-bottom:18px;">
          <h1 class="screen-title">创建你的账户</h1>
          <p class="screen-subtitle">填写邮箱、用户名与密码即可完成注册，无需验证邮件，保存完成后立即可登录。</p>
        </div>

        <div id="reg-banner" class="banner-box ${f.bannerType || 'error'} ${f.bannerMessage ? '' : 'hidden'}" style="margin-bottom:14px;" role="alert">
          ${ICONS.alert}
          <span>${escapeHtml(f.bannerMessage)}</span>
        </div>

        ${isProfileRecovery ? `
          <div class="recovery-card" style="margin-bottom:16px;">
            <div class="recovery-card-copy">
              <strong>待补全资料的账户</strong>
              <span>邮箱：${escapeHtml(pending.email)} · 用户名：${escapeHtml(pending.username)}</span>
            </div>
            <button type="button" class="btn-primary" id="btn-retry-profile-complete" ${f.submitting ? 'disabled' : ''}>
              ${f.submitting ? '正在补全资料…' : '重试补全资料'}
            </button>
          </div>
        ` : ''}

        <form id="register-form" class="form-stack" novalidate>
          <!-- Email -->
          <div class="field-group">
            <div class="field-label-row">
              <label class="field-label" for="reg-email">邮箱 *</label>
            </div>
            <div class="input-shell" id="shell-email">
              <input
                id="reg-email"
                type="email"
                inputmode="email"
                autocomplete="email"
                placeholder="name@example.com"
                value="${escapeHtml(f.email)}"
                aria-required="true"
                aria-describedby="helper-email err-email"
              />
            </div>
            <p class="field-helper" id="helper-email">不区分大小写，保留点号与加号别名；已有邮箱测试可输入 existing@example.com。</p>
            <p class="field-error hidden" id="err-email" role="alert">${ICONS.alert}<span></span></p>
          </div>

          <!-- Username -->
          <div class="field-group">
            <div class="field-label-row">
              <label class="field-label" for="reg-username">用户名 *</label>
              <span class="field-counter" id="cnt-username">0 / 30</span>
            </div>
            <div class="input-shell" id="shell-username">
              <input
                id="reg-username"
                type="text"
                autocomplete="name"
                placeholder="例如：林夏 或 Nova 🧑‍🚀"
                value="${escapeHtml(f.username)}"
                aria-required="true"
                aria-describedby="helper-username err-username"
              />
            </div>
            <p class="field-helper" id="helper-username">2–30 个字符，支持中文、普通空格与标准 Emoji，允许重名。</p>
            <p class="field-error hidden" id="err-username" role="alert">${ICONS.alert}<span></span></p>
          </div>

          <!-- Password -->
          <div class="field-group">
            <div class="field-label-row">
              <label class="field-label" for="reg-password">密码 *</label>
              <span class="field-counter" id="cnt-password">0 字符 · 0/72 字节</span>
            </div>
            <div class="input-shell with-toggle" id="shell-password">
              <input
                id="reg-password"
                type="${f.showPwd ? 'text' : 'password'}"
                autocomplete="new-password"
                placeholder="至少 10 个字符"
                value="${escapeHtml(f.password)}"
                aria-required="true"
                aria-describedby="helper-password err-password"
              />
              <button
                type="button"
                class="pw-toggle-btn"
                id="toggle-pwd"
                aria-label="${f.showPwd ? '隐藏密码' : '显示密码'}"
                aria-pressed="${f.showPwd ? 'true' : 'false'}"
              >${f.showPwd ? ICONS.eyeOff : ICONS.eye}</button>
            </div>
            <p class="field-helper" id="helper-password">至少 10 个字符且不超过 72 个 UTF-8 字节，允许空格与中文，不强制大小写混合。</p>
            <p class="field-error hidden" id="err-password" role="alert">${ICONS.alert}<span></span></p>
          </div>

          <!-- Confirm Password -->
          <div class="field-group">
            <div class="field-label-row">
              <label class="field-label" for="reg-confirm">确认密码 *</label>
            </div>
            <div class="input-shell with-toggle" id="shell-confirm">
              <input
                id="reg-confirm"
                type="${f.showConfirm ? 'text' : 'password'}"
                autocomplete="new-password"
                placeholder="再次输入完整密码"
                value="${escapeHtml(f.confirm)}"
                aria-required="true"
                aria-describedby="helper-confirm err-confirm"
              />
              <button
                type="button"
                class="pw-toggle-btn"
                id="toggle-confirm"
                aria-label="${f.showConfirm ? '隐藏确认密码' : '显示确认密码'}"
                aria-pressed="${f.showConfirm ? 'true' : 'false'}"
              >${f.showConfirm ? ICONS.eyeOff : ICONS.eye}</button>
            </div>
            <p class="field-helper" id="helper-confirm">须与上方密码逐字一致，不裁剪首尾空格。</p>
            <p class="field-error hidden" id="err-confirm" role="alert">${ICONS.alert}<span></span></p>
          </div>

          <button type="submit" class="btn-primary" id="btn-reg-submit" ${f.submitting ? 'disabled' : ''}>
            ${f.submitting ? '正在创建账户…' : (pending && pending.status === 'unknown' ? '重试提交注册' : '创建账户')}
          </button>
        </form>

        <div class="auth-footer-links">
          <button type="button" class="btn-ghost" id="btn-have-account">已有账户？返回登录</button>
        </div>
      </div>
    `;

    const inputs = {
      email: document.getElementById('reg-email'),
      username: document.getElementById('reg-username'),
      password: document.getElementById('reg-password'),
      confirm: document.getElementById('reg-confirm'),
    };
    const bannerEl = document.getElementById('reg-banner');

    function setRegBanner(type, msg) {
      f.bannerType = type || 'error';
      f.bannerMessage = msg || '';
      bannerEl.classList.remove('error', 'info', 'warning');
      bannerEl.classList.add(f.bannerType);
      if (f.bannerMessage) {
        bannerEl.querySelector('span').textContent = f.bannerMessage;
        bannerEl.classList.remove('hidden');
      } else {
        bannerEl.classList.add('hidden');
      }
    }

    function updateFieldVisual(fieldKey) {
      let res;
      if (fieldKey === 'email') res = V.validateEmail(f.email);
      if (fieldKey === 'username') res = V.validateUsername(f.username);
      if (fieldKey === 'password') res = V.validatePassword(f.password);
      if (fieldKey === 'confirm') res = V.validatePasswordConfirmation(f.confirm, f.password);

      // Update live counters
      if (fieldKey === 'username') {
        const uRes = V.validateUsername(f.username);
        document.getElementById('cnt-username').textContent = `${uRes.count} / 30`;
      }
      if (fieldKey === 'password') {
        const pRes = V.validatePassword(f.password);
        document.getElementById('cnt-password').textContent = `${pRes.codePoints} 字符 · ${pRes.bytes}/72 字节`;
      }

      const shell = document.getElementById(`shell-${fieldKey}`);
      const errEl = document.getElementById(`err-${fieldKey}`);
      const inputEl = inputs[fieldKey];
      if (f.touched[fieldKey] && !res.valid) {
        shell.classList.add('has-error');
        inputEl.setAttribute('aria-invalid', 'true');
        errEl.querySelector('span').textContent = res.message;
        errEl.classList.remove('hidden');
      } else {
        shell.classList.remove('has-error');
        inputEl.setAttribute('aria-invalid', 'false');
        errEl.classList.add('hidden');
      }
      return res;
    }

    // Initialize counters without showing errors on pristine form (FR-003)
    updateFieldVisual('username');
    updateFieldVisual('password');
    ['email', 'username', 'password', 'confirm'].forEach((k) => {
      if (f.touched[k]) updateFieldVisual(k);
    });

    Object.keys(inputs).forEach((key) => {
      inputs[key].addEventListener('input', (e) => {
        f[key] = e.target.value;
        if (key === 'email' || key === 'username') {
          state.auth.registerDraft[key] = e.target.value;
        }
        updateFieldVisual(key);
        // Password change MUST immediately re-validate confirm password (FR-003, US2-3)
        if (key === 'password' && (f.touched.confirm || f.confirm.length > 0)) {
          f.touched.confirm = true;
          updateFieldVisual('confirm');
        }
      });

      inputs[key].addEventListener('blur', () => {
        f.touched[key] = true;
        updateFieldVisual(key);
      });
    });

    // Independent visibility toggles preserving content & validation (FR-005)
    document.getElementById('toggle-pwd').addEventListener('click', () => {
      f.showPwd = !f.showPwd;
      inputs.password.type = f.showPwd ? 'text' : 'password';
      const btn = document.getElementById('toggle-pwd');
      btn.innerHTML = f.showPwd ? ICONS.eyeOff : ICONS.eye;
      btn.setAttribute('aria-label', f.showPwd ? '隐藏密码' : '显示密码');
      btn.setAttribute('aria-pressed', f.showPwd ? 'true' : 'false');
    });

    document.getElementById('toggle-confirm').addEventListener('click', () => {
      f.showConfirm = !f.showConfirm;
      inputs.confirm.type = f.showConfirm ? 'text' : 'password';
      const btn = document.getElementById('toggle-confirm');
      btn.innerHTML = f.showConfirm ? ICONS.eyeOff : ICONS.eye;
      btn.setAttribute('aria-label', f.showConfirm ? '隐藏确认密码' : '显示确认密码');
      btn.setAttribute('aria-pressed', f.showConfirm ? 'true' : 'false');
    });

    // Profile recovery action when identity exists but profile write previously failed (US3-6, FR-012)
    const retryProfileBtn = document.getElementById('btn-retry-profile-complete');
    if (retryProfileBtn && pending) {
      retryProfileBtn.addEventListener('click', () => {
        if (f.submitting) return;
        if (state.simOffline) {
          setRegBanner('error', '网络连接失败，请检查网络后重试补全资料。');
          return;
        }
        const uRes = V.validateUsername(f.username || pending.username);
        if (!uRes.valid) {
          f.touched.username = true;
          updateFieldVisual('username');
          inputs.username.focus();
          return;
        }
        f.submitting = true;
        retryProfileBtn.disabled = true;
        retryProfileBtn.textContent = '正在补全资料…';

        setTimeout(() => {
          if (state.currentView !== 'register') return;
          const acc = state.accounts.find((a) => a.id === pending.accountId);
          if (acc && !acc.profileComplete) {
            acc.name = uRes.normalized;
            acc.initial = getInitialFromName(uRes.normalized);
            acc.profileComplete = true;
          }
          state.auth.pendingRegistration = null;
          state.auth.registerResult = { email: pending.email };
          state.auth.loginEmail = pending.email;
          state.simRegisterOutcome = 'normal';
          registerEphemeral = null;
          syncInspectorUI();
          navigateTo('register_result');
        }, 420);
      });
    }

    document.getElementById('register-form').addEventListener('submit', (e) => {
      e.preventDefault();
      if (f.submitting) return; // Prevent double-click (FR-011)

      const order = ['email', 'username', 'password', 'confirm'];
      let firstInvalid = null;
      const results = {};
      order.forEach((k) => {
        f.touched[k] = true;
        results[k] = updateFieldVisual(k);
        if (!results[k].valid && !firstInvalid) firstInvalid = k;
      });

      if (firstInvalid) {
        inputs[firstInvalid].focus();
        inputs[firstInvalid].scrollIntoView({ behavior: 'smooth', block: 'center' });
        return; // Zero submission on invalid local input (FR-004)
      }

      // Clear network failure simulation (FR-012, US3-3)
      if (state.simOffline) {
        setRegBanner('error', '网络连接失败，请检查网络后重试。当前页面已保留你的输入，离开页面后密码将被清空。');
        return;
      }

      // Submit in-flight state (FR-011)
      f.submitting = true;
      setRegBanner('error', '');
      const submitBtn = document.getElementById('btn-reg-submit');
      submitBtn.disabled = true;
      submitBtn.textContent = '正在创建账户…';

      const normalizedEmail = results.email.normalized;
      const normalizedUsername = results.username.normalized;
      const rawPassword = f.password; // Never trimmed/normalized (FR-002)

      // Preserve idempotency key when retrying same email+username, generate new one on change
      const samePending = state.auth.pendingRegistration
        && state.auth.pendingRegistration.email === normalizedEmail
        && state.auth.pendingRegistration.username === normalizedUsername;
      const idempotencyKey = samePending
        ? state.auth.pendingRegistration.idempotencyKey
        : `reg_${Date.now()}_${Math.random().toString(36).slice(2, 8)}`;

      setTimeout(() => {
        if (state.currentView !== 'register') return;
        f.submitting = false;

        // Simulation: Timeout / Result Unknown (Spec 002 US3-4, US3-5, FR-012)
        if (state.simRegisterOutcome === 'timeout_unknown') {
          state.auth.registerDraft = { email: normalizedEmail, username: normalizedUsername };
          state.auth.pendingRegistration = {
            idempotencyKey,
            email: normalizedEmail,
            username: normalizedUsername,
            status: 'unknown',
            accountId: null,
          };
          // Auto-reset simulation outcome so next retry demonstrates clean idempotent recovery
          state.simRegisterOutcome = 'normal';
          syncInspectorUI();
          setRegBanner(
            'warning',
            '提交超时，当前结果未知（未宣称成功或失败）。请点击「重试提交注册」继续同一次请求，不会创建重复账户或覆盖已有凭据。'
          );
          submitBtn.disabled = false;
          submitBtn.textContent = '重试提交注册';
          return;
        }

        const existingAcc = state.accounts.find((a) => a.email === normalizedEmail);

        // Simulation: Identity created, profile write failed (Spec 002 US3-6, FR-012)
        // Never leak or modify an already-complete existing account!
        if (state.simRegisterOutcome === 'profile_failed' && (!existingAcc || !existingAcc.profileComplete)) {
          let targetAcc = existingAcc;
          if (!targetAcc) {
            targetAcc = {
              id: `u_${Date.now()}_${Math.random().toString(36).slice(2, 6)}`,
              name: '',
              initial: '新',
              email: normalizedEmail,
              password: rawPassword,
              avatarClass: 'alt-2',
              roleKey: null,
              profileComplete: false,
            };
            state.accounts.push(targetAcc);
          }
          state.auth.registerDraft = { email: normalizedEmail, username: normalizedUsername };
          state.auth.pendingRegistration = {
            idempotencyKey,
            email: normalizedEmail,
            username: normalizedUsername,
            status: 'profile_incomplete',
            accountId: targetAcc.id,
          };
          state.simRegisterOutcome = 'normal';
          syncInspectorUI();
          f.bannerType = 'warning';
          f.bannerMessage = '账户身份已创建，但用户名资料尚未保存完成。请点击「重试补全资料」，原密码将保持不变。';
          renderRegisterScreen();
          return;
        }

        // Normal completion:
        // - Existing complete account -> DO NOT overwrite password or username (US3-1, FR-010)
        // - Existing incomplete account -> complete profile while preserving original password (US3-6)
        // - New email -> create unique account immediately ready to sign in (US1-2, FR-006, FR-008)
        if (!existingAcc) {
          state.accounts.push({
            id: `u_${Date.now()}_${Math.random().toString(36).slice(2, 6)}`,
            name: normalizedUsername,
            initial: getInitialFromName(normalizedUsername),
            email: normalizedEmail,
            password: rawPassword,
            avatarClass: 'alt-2',
            roleKey: null,
            profileComplete: true,
          });
        } else if (!existingAcc.profileComplete) {
          existingAcc.name = normalizedUsername;
          existingAcc.initial = getInitialFromName(normalizedUsername);
          existingAcc.profileComplete = true;
        }

        state.auth.registerDraft = { email: normalizedEmail, username: normalizedUsername };
        state.auth.pendingRegistration = null;
        // Identical response for both new and existing emails — zero verification email, no direct session (FR-008, FR-010)
        state.auth.registerResult = { email: normalizedEmail };
        state.auth.loginEmail = normalizedEmail;
        registerEphemeral = null; // Clear passwords immediately before leaving (FR-013)
        navigateTo('register_result');
      }, 480);
    });

    document.getElementById('btn-reg-back').addEventListener('click', () => navigateTo('login'));
    document.getElementById('btn-have-account').addEventListener('click', () => navigateTo('login'));
  }

  /* ------------------------------------------------------------------------
     View 3: Register Completion Result Screen (Spec 002 FR-008, FR-010, US1-2, US3-1)
     Zero verification email; unified anti-enumeration message "可前往登录"
     ------------------------------------------------------------------------ */

  function renderRegisterResultScreen() {
    const res = state.auth.registerResult || { email: state.auth.loginEmail || 'nova@example.com' };

    screenRoot.innerHTML = `
      <div class="auth-screen">
        <div class="auth-top-bar">
          <div class="auth-brand-mark">
            <span class="brand-dot"></span>
            <span>${escapeHtml(APP_INFO.name)}</span>
          </div>
          <span class="spec-badge">无需验证邮件</span>
        </div>

        <div class="result-hero">
          <div class="result-icon-circle" aria-hidden="true">${ICONS.checkCircle}</div>
          <h1 class="screen-title">可前往登录</h1>
          <p class="screen-subtitle">
            账户请求已处理完成，全程无需查收验证邮件。现在可以使用 <strong>${escapeHtml(res.email)}</strong> 和密码直接登录应用。
          </p>
        </div>

        <div class="banner-box info" style="margin-bottom:20px;">
          <span>若该邮箱此前已注册，原账户密码、用户名与空间资料均保持不变；新创建的账户现已立即可用。</span>
        </div>

        <div class="form-stack">
          <button type="button" class="btn-primary" id="btn-result-goto-login">前往登录</button>
          <div class="auth-footer-links" style="margin-top:4px;">
            <button type="button" class="btn-ghost" id="btn-result-other-email">使用其他邮箱注册</button>
          </div>
        </div>
      </div>
    `;

    document.getElementById('btn-result-goto-login').addEventListener('click', () => {
      state.auth.loginEmail = res.email;
      loginEphemeral = null;
      navigateTo('login');
    });

    document.getElementById('btn-result-other-email').addEventListener('click', () => {
      state.auth.registerDraft = { email: '', username: '' };
      state.auth.pendingRegistration = null;
      registerEphemeral = null;
      navigateTo('register');
    });
  }

  /* ------------------------------------------------------------------------
     View 6: Profile Screen — 「我的」 (Spec 003 FR-001–FR-008)
     Read-only Personal Info (loading/success/error+retry), App Info (offline),
     Local Sign-Out with Confirmation & Session Isolation
     ------------------------------------------------------------------------ */

  function renderProfileScreen() {
    const user = getCurrentUser();
    if (!user) {
      navigateTo('login', { silentGuard: true });
      return;
    }

    const displayName = state.simProfileLongFields
      ? '林夏 · 热爱胶片与山海漫游的每日记录者 🧑‍🚀✨'
      : user.name;
    const displayEmail = state.simProfileLongFields
      ? 'linxia.daily.gallery.photos+kyoto-2026-archive@sub.dailygallery.example.com'
      : user.email;
    const profileState = state.simProfileState; // success | loading | error

    let personalInfoHtml = '';
    if (profileState === 'loading') {
      personalInfoHtml = `
        <div class="profile-card" aria-busy="true" aria-label="正在加载个人信息">
          <div class="profile-identity-row">
            <div class="skeleton-circle"></div>
            <div class="profile-identity-meta">
              <div class="skeleton-line wide"></div>
              <div class="skeleton-line short"></div>
            </div>
          </div>
          <div class="profile-status-note">
            <span>正在加载个人信息…</span>
          </div>
        </div>
      `;
    } else if (profileState === 'error') {
      personalInfoHtml = `
        <div class="profile-card profile-error-card" role="alert">
          <div class="banner-box error">
            ${ICONS.alert}
            <span>暂时无法读取个人信息，当前账号资料不可用。请检查网络后重试。</span>
          </div>
          <p class="field-helper">
            未混入其他账号的缓存数据；软件信息与退出登录仍可正常使用。
          </p>
          <button type="button" class="btn-secondary" id="btn-profile-retry">
            ${ICONS.refresh} 重试读取个人信息
          </button>
        </div>
      `;
    } else {
      personalInfoHtml = `
        <div class="profile-card">
          <div class="profile-identity-row">
            <span class="profile-avatar ${user.avatarClass || ''}" aria-hidden="true">${escapeHtml(user.initial)}</span>
            <div class="profile-identity-meta">
              <span class="profile-badge">当前登录账号 · 只读</span>
              <h2 class="profile-name-heading">${escapeHtml(displayName)}</h2>
            </div>
          </div>

          <div class="list-card profile-info-list">
            <div class="profile-field-row">
              <span class="profile-field-label">用户名</span>
              <span class="profile-field-value" id="profile-username-val">${escapeHtml(displayName)}</span>
            </div>
            <div class="profile-field-row">
              <span class="profile-field-label">注册邮箱</span>
              <span class="profile-field-value profile-email-val" id="profile-email-val">${escapeHtml(displayEmail)}</span>
            </div>
          </div>

          <p class="field-helper">
            首版个人信息仅支持只读查看；如需切换账号，请退出当前设备登录后使用目标邮箱重新登录。
          </p>
        </div>
      `;
    }

    screenRoot.innerHTML = `
      <div class="profile-screen">
        <header class="profile-top-bar">
          <button type="button" class="icon-circle-btn subtle" id="btn-profile-close" aria-label="关闭我的页面并返回">${ICONS.back}</button>
          <h1 class="profile-page-title">我的</h1>
          <div style="width:48px;" aria-hidden="true"></div>
        </header>

        <main class="profile-scroll" aria-label="我的页面内容">
          <!-- Section 1: Personal Information (FR-002, FR-003) -->
          <section class="profile-section" aria-label="个人信息">
            <div class="profile-section-header">
              <h2>个人信息</h2>
              ${state.auth.otherDeviceActive ? `<span class="profile-device-tag">其他设备在线</span>` : ''}
            </div>
            ${personalInfoHtml}
          </section>

          <!-- Section 2: Software Information (FR-007 — Always available online & offline) -->
          <section class="profile-section" aria-label="软件信息">
            <div class="profile-section-header">
              <h2>软件信息</h2>
              ${state.simOffline ? `<span class="profile-device-tag">离线可读</span>` : ''}
            </div>
            <div class="list-card">
              <div class="profile-meta-row">
                <span class="profile-field-label">应用名称</span>
                <span class="profile-meta-value" id="profile-app-name">${escapeHtml(APP_INFO.name)}</span>
              </div>
              <div class="profile-meta-row">
                <span class="profile-field-label">版本号</span>
                <span class="profile-meta-value tabular" id="profile-app-version">${escapeHtml(APP_INFO.version)}</span>
              </div>
              <div class="profile-meta-row">
                <span class="profile-field-label">构建号</span>
                <span class="profile-meta-value tabular" id="profile-app-build">${escapeHtml(APP_INFO.buildNumber)}</span>
              </div>
            </div>
          </section>

          <!-- Section 3: Sign Out (FR-004, FR-005, FR-006 — Always available online & offline) -->
          <section class="profile-section" aria-label="账号会话操作">
            <button type="button" class="btn-danger-outline profile-signout-btn" id="btn-profile-signout">
              ${ICONS.logOut}
              <span>退出登录</span>
            </button>
            <p class="field-helper" style="text-align:center;">
              仅退出当前设备登录并返回登录页；账户、空间成员关系、已发布照片与其他设备会话均保持不变。
            </p>
          </section>
        </main>
      </div>
    `;

    document.getElementById('btn-profile-close').addEventListener('click', closeProfile);

    const retryBtn = document.getElementById('btn-profile-retry');
    if (retryBtn) {
      retryBtn.addEventListener('click', () => {
        const gen = state.auth.sessionGeneration;
        state.simProfileState = 'loading';
        syncInspectorUI();
        renderProfileScreen();

        clearProfileRetryTimer();
        profileRetryTimerId = setTimeout(() => {
          profileRetryTimerId = null;
          // Guard against delayed result after sign-out or account switch (Spec 003 US2-3, FR-005)
          if (gen !== state.auth.sessionGeneration || !state.auth.loggedIn || state.currentView !== 'profile') {
            return;
          }
          if (state.simOffline) {
            state.simProfileState = 'error';
            syncInspectorUI();
            renderProfileScreen();
            showToast('当前离线，无法刷新个人信息；软件信息与退出登录仍可使用');
            return;
          }
          state.simProfileState = 'success';
          syncInspectorUI();
          renderProfileScreen();
          showToast('个人信息已刷新');
        }, 420);
      });
    }

    document.getElementById('btn-profile-signout').addEventListener('click', openSignOutConfirmDialog);
  }

  function openSignOutConfirmDialog() {
    if (signingOutInFlight) return;

    openSheet(`
      <div class="sheet-panel" role="alertdialog" aria-modal="true" aria-labelledby="signout-dialog-title">
        <div class="sheet-header">
          <h3 id="signout-dialog-title">退出当前设备登录？</h3>
          <button type="button" class="close-small-btn" id="signout-cancel-x" aria-label="取消退出">${ICONS.close}</button>
        </div>
        <div class="sheet-body">
          <p class="screen-subtitle" style="margin:0;color:var(--text-primary);">
            退出后将立即结束本机登录会话并返回登录页，清除本机缓存的个人资料与私有照片访问状态，并停止本机以当前账号发起新的分享。
          </p>
          <p class="field-helper">
            你的账户、已加入的空间、已成功发布的照片以及其他设备上的登录均不会受到影响。
          </p>
          ${state.simOffline ? `
            <div class="banner-box info">
              <span>当前处于离线状态，确认后仍会立即清除本机登录态并退出。</span>
            </div>
          ` : ''}
          <div class="btn-row signout-actions-row">
            <button type="button" class="btn-secondary" id="signout-cancel">取消</button>
            <button type="button" class="btn-danger-solid" id="signout-confirm">确认退出</button>
          </div>
        </div>
      </div>
    `, { centered: true });

    document.getElementById('signout-cancel-x').addEventListener('click', closeSheet);
    document.getElementById('signout-cancel').addEventListener('click', closeSheet);

    const confirmBtn = document.getElementById('signout-confirm');
    confirmBtn.addEventListener('click', () => {
      if (signingOutInFlight || confirmBtn.disabled) return; // Single execution on rapid double-tap (FR-004)
      confirmBtn.disabled = true;
      confirmBtn.textContent = '正在退出…';
      performLocalSignOut();
    });
  }

  /* ------------------------------------------------------------------------
     View 4: Main Page 1 — Timeline View (Spec 001 FR-002, FR-003, FR-012, FR-013)
     ------------------------------------------------------------------------ */

  function renderTimelineScreen() {
    const user = getCurrentUser();
    if (!user) {
      navigateTo('login', { silentGuard: true });
      return;
    }
    const space = getActiveSpace();

    if (!space) {
      screenRoot.innerHTML = `
        <div class="timeline-screen">
          <div class="timeline-scroll">
            <header class="timeline-header">
              <div class="auth-brand-mark">
                <span class="brand-dot"></span>
                <span>${escapeHtml(APP_INFO.name)}</span>
              </div>
              <div class="header-actions">
                <button type="button" class="icon-circle-btn" id="btn-timeline-profile" aria-label="我的">
                  ${ICONS.user}
                </button>
              </div>
            </header>
            <div class="empty-state-card" style="margin-top:20px;">
              <div class="empty-icon-circle">${ICONS.users}</div>
              <h3>尚未加入任何私人空间</h3>
              <p>你好，${escapeHtml(user.name)}。创建一个新的私人照片空间，或输入朋友发来的邀请码加入。</p>
              <button type="button" class="btn-primary" id="btn-open-space-empty">创建或加入空间</button>
            </div>
          </div>
        </div>
      `;
      document.getElementById('btn-open-space-empty').addEventListener('click', openSpaceSheet);
      document.getElementById('btn-timeline-profile').addEventListener('click', () => openProfileFrom({ view: 'timeline' }));
      return;
    }

    const settings = getUserSettings(space, user.id);
    const validPhotos = getValidPhotos(space);
    const eligible = isShareEligible(settings);
    const nextShareAt = getNextShareAt(settings);
    const cooldownText = eligible ? '当前可分享 1 张' : `${formatDuration(nextShareAt - state.now)}后可分享`;

    // Member avatar stack
    const memberAvatars = space.members.slice(0, 3).map((uid) => {
      const u = getUserById(uid);
      return `<span class="avatar-dot ${u.avatarClass}">${escapeHtml(u.initial)}</span>`;
    }).join('');

    // Group photos by rolling day bucket while keeping strict publishedAt DESC order
    const groups = [];
    validPhotos.forEach((p) => {
      const label = getDayBucketLabel(p.publishedAt);
      let g = groups.find((x) => x.label === label);
      if (!g) {
        g = { label, items: [] };
        groups.push(g);
      }
      g.items.push(p);
    });

    const feedHtml = validPhotos.length === 0
      ? `
        <div class="empty-state-card">
          <div class="empty-icon-circle">${ICONS.camera}</div>
          <h3>本周还没有有效照片</h3>
          <p>空间内照片保留滚动 7 天（168 小时）。分享一张今天的照片，开启大家的一周记录。</p>
          <button type="button" class="btn-primary" id="btn-empty-share">
            ${settings.mode === 'auto' ? '配置或立即随机分享' : '选择今日照片'}
          </button>
        </div>
      `
      : groups.map((group) => `
        <section class="day-group">
          <div class="day-heading">
            <h2>${escapeHtml(group.label)}</h2>
            <span>${group.items.length} 张有效</span>
          </div>
          ${group.items.map((p) => {
            const author = getUserById(p.authorId);
            const isMine = p.authorId === user.id;
            const remainingMs = p.expiresAt - state.now;
            const isExpiringSoon = remainingMs <= 12 * HOUR_MS;
            const ttlText = isExpiringSoon
              ? `即将到期 · 剩 ${formatDuration(remainingMs)}`
              : `剩 ${formatDuration(remainingMs)}`;

            let locActionHtml = '';
            if (p.location) {
              locActionHtml = `
                <button type="button" class="location-chip" data-jump-map="${p.id}" aria-label="在地图查看 ${escapeHtml(p.location.name)}">
                  ${ICONS.pin}
                  <span>${escapeHtml(p.location.name)}</span>
                </button>
              `;
            } else if (isMine) {
              locActionHtml = `
                <button type="button" class="location-chip add-loc" data-edit-loc="${p.id}">
                  ${ICONS.pin}
                  <span>补充位置</span>
                </button>
              `;
            }

            return `
              <article class="photo-card">
                <div class="photo-media-wrap" data-open-photo="${p.id}" role="button" tabindex="0" aria-label="查看 ${escapeHtml(author.name)} 分享的大图">
                  <img src="${p.src}" alt="${escapeHtml(p.caption)}" loading="lazy" />
                  <div class="photo-top-badges">
                    <span class="photo-glass-pill ${isExpiringSoon ? 'expiring' : ''}">
                      ${ICONS.clock} ${ttlText}
                    </span>
                  </div>
                </div>
                <div class="photo-card-footer">
                  <div class="card-author">
                    <span class="avatar-dot ${author.avatarClass}">${escapeHtml(author.initial)}</span>
                    <div class="card-author-info">
                      <span class="card-author-name">
                        ${escapeHtml(author.name)}${isMine ? '（我）' : ''}
                        <span class="tag-mode">${p.mode === 'auto' ? '随机' : '自选'}</span>
                      </span>
                      <span class="card-meta-sub">发布于 ${formatDateTime(p.publishedAt)}</span>
                    </div>
                  </div>
                  ${locActionHtml}
                </div>
              </article>
            `;
          }).join('')}
        </section>
      `).join('');

    const statusDotClass = settings.lastError ? 'alert' : (settings.paused ? 'paused' : '');
    const modeLabel = settings.mode === 'auto'
      ? (settings.paused ? '自动随机 · 已暂停' : '自动随机')
      : '手动自选';

    let statusHeadline = '';
    let statusSub = '';
    let primaryActionLabel = '';
    let primaryActionDisabled = false;

    if (settings.mode === 'manual') {
      if (eligible) {
        statusHeadline = '今天还未分享';
        statusSub = '手动自选不会自动代发，选图后预览即可确认。';
        primaryActionLabel = '选图发布';
      } else {
        statusHeadline = '24 小时内已分享 1 张';
        statusSub = `上次成功：${formatDateTime(settings.lastPublishedAt)} · 昨日照片仍保留 7 天`;
        primaryActionLabel = '冷却中';
        primaryActionDisabled = true;
      }
    } else {
      if (settings.paused) {
        statusHeadline = '本人自动分享已暂停';
        statusSub = `其他成员不受影响 · ${eligible ? '恢复后可分享' : cooldownText}`;
        primaryActionLabel = '去恢复';
      } else if (eligible) {
        statusHeadline = state.simOffline ? '离线等待恢复自动分享' : '已到自动分享时间';
        statusSub = state.simOffline
          ? '联网后将自动随机补发 1 张，不补发错过的多轮。'
          : `已选 ${settings.selectedAlbumIds.length} 个相簿 · 自动位置共享${settings.autoLocation ? '已开' : '已关'}`;
        primaryActionLabel = '立即抽图';
      } else {
        statusHeadline = '本轮自动分享已完成';
        statusSub = `下次可分享：${formatDateTime(nextShareAt)} · 24h 滚动间隔`;
        primaryActionLabel = '管理设置';
      }
    }

    screenRoot.innerHTML = `
      <div class="timeline-screen">
        <div class="timeline-scroll">
          <header class="timeline-header">
            <button type="button" class="space-selector-pill" id="btn-space-switcher" aria-label="切换或管理空间">
              <div class="space-avatar-stack">${memberAvatars}</div>
              <div class="space-title-group">
                <span class="space-name">${escapeHtml(space.name)}</span>
                <span class="space-sub">7 天内有效 · ${validPhotos.length} 张</span>
              </div>
              ${ICONS.chevronDown}
            </button>

            <div class="header-actions">
              <button type="button" class="icon-circle-btn" id="btn-share-settings" aria-label="每日分享设置">
                ${ICONS.sliders}
                <span class="status-dot ${statusDotClass}"></span>
              </button>
              <button type="button" class="icon-circle-btn" id="btn-timeline-profile" aria-label="我的">
                ${ICONS.user}
              </button>
            </div>
          </header>

          <!-- Daily Share Status Card (FR-013) -->
          <section class="share-status-card" aria-label="我的每日分享状态">
            <div class="status-card-top">
              <span class="mode-pill ${settings.paused ? 'paused' : ''}">
                <span class="dot"></span>
                ${modeLabel}
              </span>
              <span class="quota-label">${cooldownText}</span>
            </div>

            ${settings.lastError ? `
              <div class="banner-box error" style="padding:10px 12px;font-size:12px;">
                ${ICONS.alert}
                <span>${escapeHtml(settings.lastError)}</span>
              </div>
            ` : ''}

            <div class="status-card-body">
              <div class="status-copy">
                <h3>${statusHeadline}</h3>
                <p>${statusSub}</p>
              </div>
              <button type="button" class="btn-compact-dark" id="btn-status-cta" ${primaryActionDisabled ? 'disabled' : ''}>
                ${primaryActionLabel}
              </button>
            </div>
          </section>

          ${feedHtml}
        </div>

        <!-- Bottom Floating Capsules (2 Parallel Main Pages + Share Entry) -->
        <nav class="bottom-dock" aria-label="主页面切换">
          <button type="button" class="dock-capsule" id="btn-switch-map">
            ${ICONS.globe}
            <span>地球地图 (${getMapPhotos(space).length})</span>
          </button>
          <button type="button" class="dock-capsule ${eligible && !settings.paused ? 'dark-cta' : ''}" id="btn-dock-share">
            ${settings.mode === 'auto' ? ICONS.shuffle : ICONS.plus}
            <span>${eligible ? (settings.mode === 'auto' ? '自动分享' : '分享今日照片') : '分享设置'}</span>
          </button>
        </nav>
      </div>
    `;

    // Wire Timeline Events
    document.getElementById('btn-space-switcher').addEventListener('click', openSpaceSheet);
    document.getElementById('btn-share-settings').addEventListener('click', openShareSettingsSheet);
    document.getElementById('btn-timeline-profile').addEventListener('click', () => openProfileFrom({ view: 'timeline' }));
    document.getElementById('btn-switch-map').addEventListener('click', () => navigateTo('map'));

    const handleShareTrigger = () => {
      if (settings.mode === 'manual' && eligible) {
        openManualPickerSheet();
      } else if (settings.mode === 'auto' && !settings.paused && eligible) {
        triggerAutoShare(space, user.id, '自动随机分享成功');
      } else {
        openShareSettingsSheet();
      }
    };

    const statusCta = document.getElementById('btn-status-cta');
    if (statusCta) statusCta.addEventListener('click', handleShareTrigger);
    document.getElementById('btn-dock-share').addEventListener('click', handleShareTrigger);

    const emptyBtn = document.getElementById('btn-empty-share');
    if (emptyBtn) emptyBtn.addEventListener('click', handleShareTrigger);

    screenRoot.querySelectorAll('[data-open-photo]').forEach((el) => {
      el.addEventListener('click', () => openPhotoLightbox(el.dataset.openPhoto));
    });

    screenRoot.querySelectorAll('[data-jump-map]').forEach((el) => {
      el.addEventListener('click', () => {
        const pid = el.dataset.jumpMap;
        focusPhotoOnMap(pid);
      });
    });

    screenRoot.querySelectorAll('[data-edit-loc]').forEach((el) => {
      el.addEventListener('click', () => openLocationPickerForPhoto(el.dataset.editLoc));
    });
  }

  /* ------------------------------------------------------------------------
     View 5: Main Page 2 — Interactive CesiumJS-Style 3D Globe & Lv.19 Map
     Strict compliance with Constitution "地图页视觉规范":
     - Edge-to-edge interactive 3D globe defaulting to Zoom Level 19 regional map
     - All valid user photos with locations displayed & interactive on the globe
     - Smooth flyTo between Lv.19 street/2.5D-building map and full 3D Earth sphere
     ------------------------------------------------------------------------ */

  function getSpaceDefaultRegion(space) {
    const photos = getMapPhotos(space);
    if (!photos || photos.length === 0) {
      return { ...DEFAULT_GLOBE_REGION };
    }
    // Use centroid of the tightest cluster around the newest photo so Lv.19 opens right on the active neighborhood
    const anchor = photos[0].location;
    const nearby = photos.filter(
      (p) => haversineMeters(anchor.lat, anchor.lng, p.location.lat, p.location.lng) <= 350
    );
    const lat = nearby.reduce((s, p) => s + p.location.lat, 0) / nearby.length;
    const lng = nearby.reduce((s, p) => s + p.location.lng, 0) / nearby.length;
    return {
      lat,
      lng,
      zoom: DEFAULT_REGIONAL_ZOOM, // Always defaults to Level 19.0 regional map!
      pitch: DEFAULT_GLOBE_REGION.pitch,
      heading: DEFAULT_GLOBE_REGION.heading,
    };
  }

  function resetCameraToSpaceLv19(space) {
    const region = getSpaceDefaultRegion(space);
    mapCamera.lat = region.lat;
    mapCamera.lng = region.lng;
    mapCamera.zoom = region.zoom;
    mapCamera.pitch = region.pitch;
    mapCamera.heading = region.heading;
    mapCamera.selectedClusterKey = null;
  }

  function computeProjectedClusters(globe, photos) {
    const thresholdPx = 46;
    const clusters = [];
    const offscreen = [];
    const W = globe.width;
    const H = globe.height;

    photos.forEach((p) => {
      const proj = globe.project(p.location.lat, p.location.lng, 0);
      const inView =
        proj.visible &&
        proj.x >= 18 &&
        proj.x <= W - 18 &&
        proj.y >= 72 &&
        proj.y <= H - 88;

      if (!inView) {
        offscreen.push({ photo: p, proj });
        return;
      }

      let matched = null;
      for (const c of clusters) {
        if (Math.hypot(proj.x - c.screenX, proj.y - c.screenY) <= thresholdPx) {
          matched = c;
          break;
        }
      }
      if (matched) {
        matched.photos.push(p);
        const n = matched.photos.length;
        matched.screenX = (matched.screenX * (n - 1) + proj.x) / n;
        matched.screenY = (matched.screenY * (n - 1) + proj.y) / n;
      } else {
        clusters.push({
          key: `cl_${p.id}`,
          screenX: proj.x,
          screenY: proj.y,
          scale: proj.scale,
          frontness: proj.frontness,
          photos: [p],
        });
      }
    });

    return { clusters, offscreen };
  }

  function getClusterGeoSpanMeters(cluster) {
    if (!cluster || cluster.photos.length <= 1) return 0;
    let maxD = 0;
    const base = cluster.photos[0].location;
    for (let i = 1; i < cluster.photos.length; i++) {
      const d = haversineMeters(base.lat, base.lng, cluster.photos[i].location.lat, cluster.photos[i].location.lng);
      if (d > maxD) maxD = d;
    }
    return maxD;
  }

  function focusPhotoOnMap(photoId) {
    const space = getActiveSpace();
    if (!space) return;
    const p = getMapPhotos(space).find((x) => x.id === photoId);
    if (p) {
      mapCamera.lat = p.location.lat;
      mapCamera.lng = p.location.lng;
      mapCamera.zoom = DEFAULT_REGIONAL_ZOOM;
      mapCamera.pitch = DEFAULT_GLOBE_REGION.pitch;
      mapCamera.heading = DEFAULT_GLOBE_REGION.heading;
      mapCamera.selectedClusterKey = `cl_${p.id}`;
    }
    navigateTo('map');
  }

  function fitMapToMarkers(photos) {
    const space = getActiveSpace();
    if (activeGlobe && photos && photos.length > 0) {
      activeGlobe.fitBounds(
        photos.map((p) => p.location),
        { maxZoom: DEFAULT_REGIONAL_ZOOM, singleZoom: DEFAULT_REGIONAL_ZOOM, duration: 760 }
      );
      return;
    }
    resetCameraToSpaceLv19(space);
  }

  function renderMapScreen() {
    destroyActiveGlobe();

    const user = getCurrentUser();
    if (!user) {
      navigateTo('login', { silentGuard: true });
      return;
    }
    const space = getActiveSpace();
    if (!space) {
      navigateTo('timeline');
      return;
    }

    const settings = getUserSettings(space, user.id);
    const eligible = isShareEligible(settings);
    const mapPhotos = getMapPhotos(space);

    let overlayStateHtml = '';
    if (state.simMapError) {
      overlayStateHtml = `
        <div class="map-state-overlay" role="alert">
          <div class="empty-icon-circle">${ICONS.alert}</div>
          <h3>地球地图暂时无法加载</h3>
          <p>网络或地图瓦片服务暂不可用。你仍可立即返回时间线查看全部 7 天内照片，无位置分享不受影响。</p>
          <div class="map-state-btns">
            <button type="button" class="btn-secondary" id="btn-map-retry">重试加载</button>
            <button type="button" class="btn-primary" id="btn-map-error-tl">返回时间线</button>
          </div>
        </div>
      `;
    } else if (mapPhotos.length === 0) {
      overlayStateHtml = `
        <div class="map-state-overlay">
          <div class="empty-icon-circle">${ICONS.pin}</div>
          <h3>本周暂无带位置的照片</h3>
          <p>仅展示 168 小时内明确共享位置的照片；未共享位置的照片仍可在时间线完整查看。</p>
          <div class="map-state-btns">
            <button type="button" class="btn-primary" id="btn-map-empty-tl">返回时间线</button>
          </div>
        </div>
      `;
    }

    screenRoot.innerHTML = `
      <div class="map-screen">
        <!-- Subtle top white fade ONLY for status bar readability -->
        <div class="map-top-fade"></div>

        <!-- Edge-to-edge interactive 3D CesiumJS-style Globe & Lv.19 Map -->
        <div class="map-viewport" id="map-viewport">
          <canvas class="globe-canvas" id="globe-canvas" aria-label="可交互 3D 地球与 19 级区域地图"></canvas>
          <div class="globe-markers-layer" id="globe-markers-layer"></div>
          <div class="globe-beacons-layer" id="globe-beacons-layer"></div>
        </div>

        <!-- Top Left & Right White Circular Floating Buttons -->
        <div class="map-top-controls">
          <button type="button" class="icon-circle-btn" id="btn-map-spaces" aria-label="切换空间">
            ${ICONS.users}
          </button>

          <button type="button" class="map-space-pill" id="btn-map-space-label">
            <span>${escapeHtml(space.name)}</span>
            <span class="count" id="map-pill-meta">· ${mapPhotos.length} 张 · Lv.${mapCamera.zoom.toFixed(0)}</span>
          </button>

          <div class="map-top-right-group">
            <button type="button" class="icon-circle-btn" id="btn-map-settings" aria-label="每日分享设置">
              ${ICONS.sliders}
            </button>
            <button type="button" class="icon-circle-btn" id="btn-map-profile" aria-label="我的">
              ${ICONS.user}
            </button>
          </div>
        </div>

        <!-- Bottom-Right Viewport Controls (Globe/Lv.19 Toggle, 3D Tilt, Zoom, Fit; No GPS tracking) -->
        <div class="map-right-controls" id="map-right-controls">
          <button type="button" class="icon-circle-btn" id="btn-globe-toggle" title="切换 3D 地球全景 / 19 级区域地图" aria-label="切换 3D 地球与 19 级区域地图">
            ${ICONS.globe}
          </button>
          <button type="button" class="icon-circle-btn" id="btn-globe-tilt" title="切换 3D 倾斜 / 2D 俯视视角" aria-label="切换 3D 倾斜视角">
            3D
          </button>
          <button type="button" class="icon-circle-btn" id="btn-zoom-in" aria-label="放大地图">${ICONS.plus}</button>
          <button type="button" class="icon-circle-btn" id="btn-zoom-out" aria-label="缩小地图">${ICONS.minus}</button>
          <button type="button" class="icon-circle-btn" id="btn-map-fit" aria-label="重置视野显示全部点位">${ICONS.fit}</button>
        </div>

        <!-- Live CesiumJS-style Telemetry Pill -->
        <div class="map-attribution" id="globe-telemetry">
          <span class="lv-dot"></span>
          <span id="globe-telemetry-text">Lv.19.0 · 区域地图</span>
        </div>

        ${overlayStateHtml}
        <div id="globe-preview-slot"></div>

        <!-- Independent White Floating Bottom Capsules -->
        <nav class="bottom-dock" aria-label="地球底部导航">
          <button type="button" class="dock-capsule" id="btn-back-timeline">
            ${ICONS.timeline}
            <span>时间线</span>
          </button>
          <button type="button" class="dock-capsule ${eligible && !settings.paused ? 'dark-cta' : ''}" id="btn-map-share">
            ${settings.mode === 'auto' ? ICONS.shuffle : ICONS.plus}
            <span>${eligible ? (settings.mode === 'auto' ? '自动分享' : '发今日照片') : '今日已分享'}</span>
          </button>
        </nav>
      </div>
    `;

    const viewport = document.getElementById('map-viewport');
    const canvas = document.getElementById('globe-canvas');
    const markersLayer = document.getElementById('globe-markers-layer');
    const beaconsLayer = document.getElementById('globe-beacons-layer');
    const previewSlot = document.getElementById('globe-preview-slot');
    const rightControls = document.getElementById('map-right-controls');
    const pillMeta = document.getElementById('map-pill-meta');
    const telemetryText = document.getElementById('globe-telemetry-text');
    const btnGlobeToggle = document.getElementById('btn-globe-toggle');
    const btnGlobeTilt = document.getElementById('btn-globe-tilt');

    const viewW = viewport.clientWidth || appFrame.clientWidth || 390;
    const viewH = viewport.clientHeight || appFrame.clientHeight || 844;

    let currentClusters = [];
    let lastClusterSignature = '';
    let lastBeaconSignature = '';

    function renderPreviewCard(selectedCluster) {
      const showSingle = selectedCluster && selectedCluster.photos.length === 1 && !state.simMapError;
      rightControls.classList.toggle('raised', Boolean(showSingle));
      const telemetryEl = document.getElementById('globe-telemetry');
      if (telemetryEl) telemetryEl.classList.toggle('hidden', Boolean(showSingle));

      if (!showSingle) {
        previewSlot.innerHTML = '';
        return;
      }

      const previewPhoto = selectedCluster.photos[0];
      const author = getUserById(previewPhoto.authorId);
      const remaining = formatDuration(previewPhoto.expiresAt - state.now);

      previewSlot.innerHTML = `
        <div class="map-preview-card" role="region" aria-label="照片位置详情">
          <img class="map-preview-thumb" src="${previewPhoto.src}" alt="${escapeHtml(previewPhoto.caption)}" id="btn-preview-open-full" />
          <div class="map-preview-info">
            <div class="map-preview-top">
              <span class="map-preview-place">${escapeHtml(previewPhoto.location.name)}</span>
              <button type="button" class="close-small-btn" id="btn-close-preview" aria-label="关闭预览">${ICONS.close}</button>
            </div>
            <span class="map-preview-meta">${escapeHtml(author.name)} · ${formatDateTime(previewPhoto.publishedAt)} · 剩 ${remaining}</span>
            <div class="map-preview-actions">
              <button type="button" class="mini-pill-btn dark" id="btn-preview-detail">查看大图</button>
              ${previewPhoto.authorId === user.id ? `
                <button type="button" class="mini-pill-btn light" id="btn-preview-edit-loc">编辑位置</button>
              ` : ''}
            </div>
          </div>
        </div>
      `;

      document.getElementById('btn-close-preview').addEventListener('click', () => {
        mapCamera.selectedClusterKey = null;
        syncOverlays(true);
      });
      document.getElementById('btn-preview-open-full').addEventListener('click', () => openPhotoLightbox(previewPhoto.id));
      document.getElementById('btn-preview-detail').addEventListener('click', () => openPhotoLightbox(previewPhoto.id));
      const editLocBtn = document.getElementById('btn-preview-edit-loc');
      if (editLocBtn) editLocBtn.addEventListener('click', () => openLocationPickerForPhoto(previewPhoto.id));
    }

    function syncOverlays(forceRebuild = false) {
      if (!activeGlobe) return;
      const tel = activeGlobe.formatTelemetry();

      // Sync persisted camera coordinates
      mapCamera.lat = activeGlobe.camera.lat;
      mapCamera.lng = activeGlobe.camera.lng;
      mapCamera.zoom = activeGlobe.camera.zoom;
      mapCamera.pitch = activeGlobe.camera.pitch;
      mapCamera.heading = activeGlobe.camera.heading;

      pillMeta.textContent = `· ${mapPhotos.length} 张 · ${tel.zoomLabel}`;
      telemetryText.textContent = `${tel.zoomLabel} · ${tel.altLabel} · ${tel.coordLabel}`;

      // Toggle button visual: when in 3D Globe view, show "19级" to fly right back; when in Lv.19, show Globe icon
      if (tel.isGlobeView) {
        btnGlobeToggle.innerHTML = '19级';
        btnGlobeToggle.classList.add('active-mode');
      } else {
        btnGlobeToggle.innerHTML = ICONS.globe;
        btnGlobeToggle.classList.remove('active-mode');
      }

      const is3DTilt = activeGlobe.camera.pitch > 12 && !tel.isGlobeView;
      btnGlobeTilt.textContent = tel.isGlobeView ? '3D' : (is3DTilt ? '3D' : '2D');
      btnGlobeTilt.classList.toggle('active-mode', is3DTilt || tel.isGlobeView);

      if (state.simMapError || mapPhotos.length === 0) {
        markersLayer.innerHTML = '';
        beaconsLayer.innerHTML = '';
        renderPreviewCard(null);
        return;
      }

      const { clusters, offscreen } = computeProjectedClusters(activeGlobe, mapPhotos);
      currentClusters = clusters;

      // Resolve selected cluster across zoom changes
      let selectedCluster = clusters.find((c) => c.key === mapCamera.selectedClusterKey);
      if (!selectedCluster && mapCamera.selectedClusterKey) {
        const prevId = mapCamera.selectedClusterKey.replace(/^cl_/, '');
        selectedCluster = clusters.find((c) => c.photos.some((p) => p.id === prevId));
        if (selectedCluster) mapCamera.selectedClusterKey = selectedCluster.key;
      }

      const selectedIds = selectedCluster ? selectedCluster.photos.map((p) => p.id) : [];
      activeGlobe.setPhotos(mapPhotos, selectedIds);

      const sig = clusters
        .map((c) => `${c.key}:${c.photos.length}:${c.key === mapCamera.selectedClusterKey ? 1 : 0}`)
        .join('|');

      if (forceRebuild || sig !== lastClusterSignature) {
        lastClusterSignature = sig;
        markersLayer.innerHTML = clusters.map((c) => {
          const lead = c.photos[0];
          const author = getUserById(lead.authorId);
          const isCluster = c.photos.length > 1;
          const isSelected = c.key === mapCamera.selectedClusterKey;
          return `
            <button
              type="button"
              class="map-marker ${isCluster ? 'cluster' : ''} ${isSelected ? 'selected' : ''}"
              data-cluster-key="${c.key}"
              aria-label="${isCluster ? `同区域 ${c.photos.length} 张照片` : `${escapeHtml(author.name)} · ${escapeHtml(lead.location.name)}`}"
            >
              <img src="${lead.src}" alt="" />
              ${isCluster
                ? `<span class="cluster-count-badge">${c.photos.length}</span>`
                : `<span class="marker-author-dot">${escapeHtml(author.initial)}</span>`
              }
            </button>
          `;
        }).join('');

        markersLayer.querySelectorAll('.map-marker').forEach((btn) => {
          btn.addEventListener('click', (e) => {
            e.stopPropagation();
            const key = btn.dataset.clusterKey;
            const cluster = currentClusters.find((c) => c.key === key);
            if (!cluster) return;

            mapCamera.selectedClusterKey = key;
            if (cluster.photos.length > 1) {
              const spanM = getClusterGeoSpanMeters(cluster);
              // If zoomed out on Earth and photos are distinct spots, smoothly fly in like CesiumJS!
              if (activeGlobe.camera.zoom < 17.2 && spanM > 18) {
                activeGlobe.fitBounds(
                  cluster.photos.map((p) => p.location),
                  { maxZoom: DEFAULT_REGIONAL_ZOOM, duration: 720 }
                );
                syncOverlays(true);
              } else {
                syncOverlays(true);
                openClusterSheet(cluster);
              }
            } else {
              const loc = cluster.photos[0].location;
              if (activeGlobe.camera.zoom < 16.5) {
                activeGlobe.flyTo({
                  lat: loc.lat,
                  lng: loc.lng,
                  zoom: DEFAULT_REGIONAL_ZOOM,
                  pitch: DEFAULT_GLOBE_REGION.pitch,
                  heading: DEFAULT_GLOBE_REGION.heading,
                }, 760);
              }
              syncOverlays(true);
            }
          });
        });

        renderPreviewCard(selectedCluster);
      }

      // Fast 60fps in-place transform positioning (lifted cleanly onto the 3D billboard stem!)
      const markerEls = markersLayer.children;
      for (let i = 0; i < clusters.length && i < markerEls.length; i++) {
        const c = clusters[i];
        const isSel = c.key === mapCamera.selectedClusterKey;
        const stemLift = isSel ? 24 : 16;
        const sc = isSel ? 1.16 : Math.max(0.84, Math.min(1.06, c.scale || 1));
        markerEls[i].style.transform = `translate3d(${c.screenX.toFixed(1)}px, ${(c.screenY - stemLift).toFixed(1)}px, 0) translate(-50%, -100%) scale(${sc.toFixed(3)})`;
      }

      // Off-screen photo beacons (only shown if any located photo is outside viewport / far side of Earth)
      const shownOffscreen = offscreen.slice(0, 3);
      const bSig = shownOffscreen.map((item) => item.photo.id).join('|');
      if (forceRebuild || bSig !== lastBeaconSignature) {
        lastBeaconSignature = bSig;
        beaconsLayer.innerHTML = shownOffscreen.map(({ photo }) => `
          <button type="button" class="offscreen-photo-beacon" data-fly-photo="${photo.id}" title="飞往 ${escapeHtml(photo.location.name)}">
            <img src="${photo.src}" alt="" />
            <span>${escapeHtml(photo.location.name.split('·')[0])}</span>
          </button>
        `).join('');

        beaconsLayer.querySelectorAll('[data-fly-photo]').forEach((btn) => {
          btn.addEventListener('click', (e) => {
            e.stopPropagation();
            const target = mapPhotos.find((p) => p.id === btn.dataset.flyPhoto);
            if (!target || !activeGlobe) return;
            mapCamera.selectedClusterKey = `cl_${target.id}`;
            activeGlobe.flyTo({
              lat: target.location.lat,
              lng: target.location.lng,
              zoom: DEFAULT_REGIONAL_ZOOM,
              pitch: DEFAULT_GLOBE_REGION.pitch,
              heading: DEFAULT_GLOBE_REGION.heading,
            }, 880);
          });
        });
      }

      const beaconEls = beaconsLayer.children;
      const W = activeGlobe.width;
      const H = activeGlobe.height;
      for (let i = 0; i < shownOffscreen.length && i < beaconEls.length; i++) {
        const { photo, proj } = shownOffscreen[i];
        let dx = proj.visible ? proj.x - W * 0.5 : (photo.location.lng - activeGlobe.camera.lng);
        let dy = proj.visible ? proj.y - H * 0.5 : -(photo.location.lat - activeGlobe.camera.lat);
        if (Math.abs(dx) < 1e-3 && Math.abs(dy) < 1e-3) dx = 1;
        const angle = Math.atan2(dy, dx);
        const rx = W * 0.5 - 54;
        const ry = H * 0.5 - 150;
        const bx = Math.max(54, Math.min(W - 54, W * 0.5 + Math.cos(angle) * rx));
        const by = Math.max(122, Math.min(H - 168, H * 0.5 + Math.sin(angle) * ry + i * 28));
        beaconEls[i].style.left = `${bx.toFixed(1)}px`;
        beaconEls[i].style.top = `${by.toFixed(1)}px`;
      }
    }

    activeGlobe = new CesiumStyleGlobe({
      canvas,
      width: viewW,
      height: viewH,
      camera: { ...mapCamera },
      getOffline: () => state.simOffline,
      getMapError: () => state.simMapError,
      onCameraChange: () => syncOverlays(false),
      onTap: () => {
        if (mapCamera.selectedClusterKey) {
          mapCamera.selectedClusterKey = null;
          syncOverlays(true);
        }
      },
    });
    window.__dailyGalleryGlobe = () => activeGlobe;

    activeGlobe.setPhotos(mapPhotos, []);
    syncOverlays(true);

    // Viewport Controls
    btnGlobeToggle.addEventListener('click', () => {
      if (!activeGlobe) return;
      activeGlobe.toggleGlobeRegional(getSpaceDefaultRegion(space));
    });

    btnGlobeTilt.addEventListener('click', () => {
      if (!activeGlobe) return;
      if (activeGlobe.camera.zoom < 6.5) {
        // In orbital view, clicking 3D/2D returns to tilted Lv.19 regional map
        activeGlobe.flyTo(getSpaceDefaultRegion(space), 880);
      } else {
        activeGlobe.toggleTilt();
      }
    });

    document.getElementById('btn-zoom-in').addEventListener('click', () => {
      if (activeGlobe) activeGlobe.zoomBy(1.4, 280);
    });
    document.getElementById('btn-zoom-out').addEventListener('click', () => {
      if (activeGlobe) activeGlobe.zoomBy(-1.4, 280);
    });
    document.getElementById('btn-map-fit').addEventListener('click', () => {
      fitMapToMarkers(mapPhotos);
    });

    // Navigation & Sheets
    document.getElementById('btn-map-spaces').addEventListener('click', openSpaceSheet);
    document.getElementById('btn-map-space-label').addEventListener('click', openSpaceSheet);
    document.getElementById('btn-map-settings').addEventListener('click', openShareSettingsSheet);
    document.getElementById('btn-map-profile').addEventListener('click', () => openProfileFrom({ view: 'map' }));
    document.getElementById('btn-back-timeline').addEventListener('click', () => navigateTo('timeline'));

    document.getElementById('btn-map-share').addEventListener('click', () => {
      if (settings.mode === 'manual' && eligible) openManualPickerSheet();
      else if (settings.mode === 'auto' && !settings.paused && eligible) triggerAutoShare(space, user.id, '自动随机分享成功');
      else openShareSettingsSheet();
    });

    const retryBtn = document.getElementById('btn-map-retry');
    if (retryBtn) {
      retryBtn.addEventListener('click', () => {
        state.simMapError = false;
        syncInspectorUI();
        renderMapScreen();
      });
    }
    const errTlBtn = document.getElementById('btn-map-error-tl');
    if (errTlBtn) errTlBtn.addEventListener('click', () => navigateTo('timeline'));
    const emptyTlBtn = document.getElementById('btn-map-empty-tl');
    if (emptyTlBtn) emptyTlBtn.addEventListener('click', () => navigateTo('timeline'));
  }

  /* ------------------------------------------------------------------------
     Multi-Photo Cluster Expansion Sheet (FR-015)
     ------------------------------------------------------------------------ */

  function openClusterSheet(cluster) {
    const placeTitle = cluster.photos[0]?.location?.name || '同一地点';
    openSheet(`
      <div class="sheet-panel">
        <div class="sheet-handle"></div>
        <div class="sheet-header">
          <div>
            <h3>${escapeHtml(placeTitle)}</h3>
            <span class="list-row-sub">共 ${cluster.photos.length} 张 7 天内照片，点击逐张查看</span>
          </div>
          <button type="button" class="close-small-btn" id="sheet-close-btn" aria-label="关闭">${ICONS.close}</button>
        </div>
        <div class="sheet-body">
          <div class="cluster-list">
            ${cluster.photos.map((p) => {
              const author = getUserById(p.authorId);
              const remaining = formatDuration(p.expiresAt - state.now);
              return `
                <button type="button" class="cluster-row" data-cluster-photo="${p.id}">
                  <img src="${p.src}" alt="${escapeHtml(p.caption)}" />
                  <div class="list-row-text">
                    <span class="list-row-title">${escapeHtml(author.name)} · ${escapeHtml(p.caption)}</span>
                    <span class="list-row-sub">发布于 ${formatDateTime(p.publishedAt)}</span>
                    <span class="list-row-sub">剩余有效期 ${remaining}</span>
                  </div>
                </button>
              `;
            }).join('')}
          </div>
        </div>
      </div>
    `);

    document.getElementById('sheet-close-btn').addEventListener('click', closeSheet);
    sheetPortal.querySelectorAll('[data-cluster-photo]').forEach((btn) => {
      btn.addEventListener('click', () => openPhotoLightbox(btn.dataset.clusterPhoto));
    });
  }

  /* ------------------------------------------------------------------------
     Photo Fullscreen Lightbox + Author-Only Location Editing (FR-017)
     Note: No save/download button per Spec Assumptions!
     ------------------------------------------------------------------------ */

  function openPhotoLightbox(photoId) {
    const space = getActiveSpace();
    if (!space) return;
    const photo = getValidPhotos(space).find((p) => p.id === photoId);
    if (!photo) {
      closeSheet();
      showToast('该照片已满 168 小时到期并停止访问');
      render();
      return;
    }

    const user = getCurrentUser();
    const author = getUserById(photo.authorId);
    const isMine = photo.authorId === user.id;
    const remaining = formatDuration(photo.expiresAt - state.now);

    openSheet(`
      <div class="lightbox-panel" role="dialog" aria-label="照片大图详情">
        <div class="lightbox-top">
          <button type="button" class="lightbox-close" id="lb-close" aria-label="关闭大图">${ICONS.close}</button>
          <span class="photo-glass-pill">${ICONS.clock} 剩余 ${remaining}</span>
          <div style="width:48px;"></div>
        </div>

        <div class="lightbox-stage">
          <img src="${photo.src}" alt="${escapeHtml(photo.caption)}" />
        </div>

        <div class="lightbox-bottom">
          <div class="lightbox-meta-row">
            <div class="card-author">
              <span class="avatar-dot ${author.avatarClass}">${escapeHtml(author.initial)}</span>
              <div>
                <div style="font-size:15px;font-weight:700;">${escapeHtml(author.name)}${isMine ? '（我）' : ''}</div>
                <div style="font-size:12px;color:rgba(255,255,255,0.72);">
                  发布于 ${formatDateTime(photo.publishedAt)} · ${photo.mode === 'auto' ? '自动随机' : '手动自选'}
                </div>
              </div>
            </div>
          </div>

          <div style="font-size:13px;color:rgba(255,255,255,0.86);display:flex;align-items:center;gap:6px;">
            ${ICONS.pin}
            <span>${photo.location ? escapeHtml(photo.location.name) : '未共享位置（仅在时间线可见）'}</span>
          </div>

          <div class="lightbox-actions">
            ${photo.location ? `
              <button type="button" class="lightbox-pill" id="lb-goto-map">${ICONS.map} 在地图定位</button>
            ` : ''}
            ${isMine ? `
              <button type="button" class="lightbox-pill" id="lb-edit-loc">
                ${ICONS.pin} ${photo.location ? '修改位置' : '补充位置'}
              </button>
              ${photo.location ? `
                <button type="button" class="lightbox-pill danger" id="lb-remove-loc">移除位置</button>
              ` : ''}
            ` : `
              <span style="font-size:12px;color:rgba(255,255,255,0.58);padding:8px 0;">仅照片作者本人可补充或移除位置</span>
            `}
          </div>
        </div>
      </div>
    `);

    document.getElementById('lb-close').addEventListener('click', closeSheet);

    const gotoMapBtn = document.getElementById('lb-goto-map');
    if (gotoMapBtn) {
      gotoMapBtn.addEventListener('click', () => focusPhotoOnMap(photo.id));
    }

    const editLocBtn = document.getElementById('lb-edit-loc');
    if (editLocBtn) {
      editLocBtn.addEventListener('click', () => openLocationPickerForPhoto(photo.id));
    }

    const removeLocBtn = document.getElementById('lb-remove-loc');
    if (removeLocBtn) {
      removeLocBtn.addEventListener('click', () => {
        photo.location = null;
        mapCamera.selectedClusterKey = null;
        showToast('已移除位置：地图标记消失，时间线照片与有效期不变');
        closeSheet();
        render();
      });
    }
  }

  /* ------------------------------------------------------------------------
     Interactive 3D Globe / Lv.19 Location Picker (FR-016 / FR-017)
     ------------------------------------------------------------------------ */

  function openLocationPicker(initialLoc, onConfirm, onCancel) {
    let picked = initialLoc && Number.isFinite(initialLoc.lat)
      ? { ...initialLoc }
      : { ...MAP_LANDMARKS[0] };

    openSheet(`
      <div class="sheet-panel">
        <div class="sheet-handle"></div>
        <div class="sheet-header">
          <h3>在球体地图上选择位置</h3>
          <button type="button" class="close-small-btn" id="loc-pick-cancel" aria-label="取消">${ICONS.close}</button>
        </div>
        <div class="sheet-body">
          <p class="field-helper">拖拽、缩放或点击下方 19 级球体地图任意位置打点，也可一键飞往热门地标。</p>

          <div class="mini-map-picker" id="mini-map-box">
            <canvas class="globe-canvas" id="picker-globe-canvas"></canvas>
            <div class="mini-map-pin" id="mini-map-pin" style="left:50%; top:50%;"></div>
          </div>

          <div class="inspector-chips" id="picker-landmark-chips">
            ${MAP_LANDMARKS.map((lm, idx) => `
              <button type="button" class="chip-btn ${picked.name === lm.name ? 'active' : ''}" data-lm-idx="${idx}">${escapeHtml(lm.name)}</button>
            `).join('')}
          </div>

          <div class="field-group">
            <label class="field-label" for="loc-name-input">位置名称</label>
            <div class="input-shell">
              <input id="loc-name-input" type="text" value="${escapeHtml(picked.name)}" placeholder="输入地点名称" />
            </div>
          </div>

          <div class="btn-row">
            <button type="button" class="btn-secondary" id="loc-pick-skip">取消</button>
            <button type="button" class="btn-primary" id="loc-pick-save">确认此位置</button>
          </div>
        </div>
      </div>
    `);

    const mapBox = document.getElementById('mini-map-box');
    const pickerCanvas = document.getElementById('picker-globe-canvas');
    const pinEl = document.getElementById('mini-map-pin');
    const nameInput = document.getElementById('loc-name-input');
    const chipsWrap = document.getElementById('picker-landmark-chips');

    function syncPinPosition() {
      if (!activePickerGlobe) return;
      const p = activePickerGlobe.project(picked.lat, picked.lng, 0);
      if (p.visible) {
        pinEl.style.display = 'flex';
        pinEl.style.left = `${p.x.toFixed(1)}px`;
        pinEl.style.top = `${p.y.toFixed(1)}px`;
      } else {
        pinEl.style.display = 'none';
      }
    }

    activePickerGlobe = new CesiumStyleGlobe({
      canvas: pickerCanvas,
      width: mapBox.clientWidth || 350,
      height: mapBox.clientHeight || 240,
      camera: {
        lat: picked.lat,
        lng: picked.lng,
        zoom: DEFAULT_REGIONAL_ZOOM,
        pitch: 18,
        heading: 0,
      },
      getOffline: () => state.simOffline,
      getMapError: () => false,
      onCameraChange: syncPinPosition,
      onTap: (geo) => {
        if (!geo) return;
        picked.lat = +geo.lat.toFixed(5);
        picked.lng = +geo.lng.toFixed(5);
        if (!nameInput.value.trim() || MAP_LANDMARKS.some((l) => l.name === nameInput.value) || nameInput.value.startsWith('自选点位')) {
          picked.name = `自选点位 (${picked.lat.toFixed(4)}, ${picked.lng.toFixed(4)})`;
          nameInput.value = picked.name;
        }
        chipsWrap.querySelectorAll('.chip-btn').forEach((b) => b.classList.remove('active'));
        syncPinPosition();
      },
    });
    syncPinPosition();

    chipsWrap.querySelectorAll('[data-lm-idx]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const lm = MAP_LANDMARKS[Number(btn.dataset.lmIdx)];
        picked = { ...lm };
        nameInput.value = picked.name;
        chipsWrap.querySelectorAll('.chip-btn').forEach((b) => b.classList.toggle('active', b === btn));
        if (activePickerGlobe) {
          activePickerGlobe.flyTo({ lat: picked.lat, lng: picked.lng, zoom: DEFAULT_REGIONAL_ZOOM, pitch: 18, heading: 0 }, 650);
        }
      });
    });

    nameInput.addEventListener('input', (e) => {
      picked.name = e.target.value;
    });

    const doCancel = () => {
      destroyPickerGlobe();
      if (onCancel) onCancel();
      else closeSheet();
    };

    document.getElementById('loc-pick-cancel').addEventListener('click', doCancel);
    document.getElementById('loc-pick-skip').addEventListener('click', doCancel);
    document.getElementById('loc-pick-save').addEventListener('click', () => {
      picked.name = (picked.name || '').trim() || '自选地点';
      picked.source = 'manual';
      destroyPickerGlobe();
      onConfirm(picked);
    });
  }

  function openLocationPickerForPhoto(photoId) {
    const space = getActiveSpace();
    const user = getCurrentUser();
    const photo = getValidPhotos(space).find((p) => p.id === photoId);
    if (!photo) return;
    if (photo.authorId !== user.id) {
      showToast('仅照片作者可修改位置');
      return;
    }

    openLocationPicker(
      photo.location,
      (loc) => {
        photo.location = loc;
        showToast('已更新照片位置：地图已同步，7 天到期时间不变');
        closeSheet();
        render();
      },
      () => closeSheet()
    );
  }

  /* ------------------------------------------------------------------------
     Manual Photo Picker (Staggered Grid) + Publish Preview (FR-007, FR-016)
     ------------------------------------------------------------------------ */

  function openManualPickerSheet() {
    const space = getActiveSpace();
    const user = getCurrentUser();
    const settings = getUserSettings(space, user.id);
    let selectedId = null;

    function renderPicker() {
      openSheet(`
        <div class="sheet-panel">
          <div class="sheet-handle"></div>
          <div class="sheet-header">
            <div>
              <h3>选择今日照片</h3>
              <span class="list-row-sub">已授权手机相册 · 取消不消耗 24h 名额</span>
            </div>
            <button type="button" class="close-small-btn" id="picker-close" aria-label="关闭">${ICONS.close}</button>
          </div>
          <div class="sheet-body">
            <div class="picker-grid">
              ${DEVICE_LIBRARY.map((item) => {
                const isSel = selectedId === item.id;
                return `
                  <div class="picker-item ${item.aspect} ${isSel ? 'selected' : ''}" data-pick-id="${item.id}" role="button" tabindex="0">
                    <img src="${item.src}" alt="${escapeHtml(item.caption)}" />
                    <span class="picker-check">${isSel ? ICONS.check : ''}</span>
                    ${item.exifLocation ? `<span class="picker-loc-tag">含拍摄位置</span>` : ''}
                  </div>
                `;
              }).join('')}
            </div>

            <button type="button" class="btn-primary" id="btn-picker-next" ${selectedId ? '' : 'disabled'}>
              下一步：预览并确认位置
            </button>
          </div>
        </div>
      `);

      document.getElementById('picker-close').addEventListener('click', closeSheet);
      sheetPortal.querySelectorAll('[data-pick-id]').forEach((el) => {
        el.addEventListener('click', () => {
          selectedId = el.dataset.pickId;
          renderPicker();
        });
      });

      document.getElementById('btn-picker-next').addEventListener('click', () => {
        const picked = DEVICE_LIBRARY.find((x) => x.id === selectedId);
        if (!picked) return;
        openManualPreviewSheet(picked, settings);
      });
    }

    renderPicker();
  }

  function openManualPreviewSheet(item, settings) {
    const space = getActiveSpace();
    const user = getCurrentUser();
    let draftLocation = item.exifLocation ? { ...item.exifLocation, source: 'exif' } : null;

    function renderPreview() {
      const eligible = isShareEligible(settings);
      openSheet(`
        <div class="sheet-panel">
          <div class="sheet-handle"></div>
          <div class="sheet-header">
            <h3>发布前预览</h3>
            <button type="button" class="close-small-btn" id="prev-close" aria-label="取消">${ICONS.close}</button>
          </div>
          <div class="sheet-body">
            <div style="border-radius:24px;overflow:hidden;aspect-ratio:4/3;background:#EFEFEC;">
              <img src="${item.src}" alt="${escapeHtml(item.caption)}" style="width:100%;height:100%;object-fit:cover;display:block;" />
            </div>

            <div class="list-card">
              <div class="list-row">
                <div class="list-row-text">
                  <span class="list-row-title">
                    ${draftLocation ? `将共享位置：${escapeHtml(draftLocation.name)}` : '不共享位置（仅在时间线展示）'}
                  </span>
                  <span class="list-row-sub">
                    ${draftLocation
                      ? (draftLocation.source === 'exif' ? '来自照片拍摄位置，非当前定位；发布前可随时移除' : '手动在地图选定，不读取手机实时定位')
                      : '此照片无拍摄位置或已移除，可手动选点或直接发布'}
                  </span>
                </div>
              </div>
              <div class="list-row" style="gap:8px;">
                <button type="button" class="btn-secondary" style="flex:1;min-height:42px;font-size:13px;" id="btn-prev-pick-loc">
                  ${ICONS.pin} ${draftLocation ? '修改选点' : '地图手动选点'}
                </button>
                ${draftLocation ? `
                  <button type="button" class="btn-danger-outline" style="flex:1;min-height:42px;font-size:13px;" id="btn-prev-rm-loc">
                    移除位置
                  </button>
                ` : ''}
              </div>
            </div>

            <p class="field-helper" style="text-align:center;">
              发布到「${escapeHtml(space.name)}」，保留 7 天（168 小时），不会替换你昨天发布的照片。
            </p>

            ${!eligible ? `
              <div class="banner-box error">${ICONS.alert}<span>距上次成功发布未满 24 小时，暂不可发布第二张。</span></div>
            ` : ''}

            <button type="button" class="btn-primary" id="btn-confirm-publish" ${eligible ? '' : 'disabled'}>
              确认发布到空间
            </button>
          </div>
        </div>
      `);

      document.getElementById('prev-close').addEventListener('click', closeSheet);
      document.getElementById('btn-prev-pick-loc').addEventListener('click', () => {
        openLocationPicker(
          draftLocation,
          (loc) => {
            draftLocation = loc;
            renderPreview();
          },
          () => renderPreview()
        );
      });

      const rmBtn = document.getElementById('btn-prev-rm-loc');
      if (rmBtn) {
        rmBtn.addEventListener('click', () => {
          draftLocation = null;
          renderPreview();
        });
      }

      document.getElementById('btn-confirm-publish').addEventListener('click', () => {
        if (state.simOffline) {
          showToast('当前离线上传中断：未消耗今日名额，请联网后重试');
          return;
        }
        if (!isShareEligible(settings)) {
          showToast('24 小时内仅可成功发布一张');
          return;
        }
        const newPhoto = {
          id: `ph_${Date.now()}`,
          spaceId: space.id,
          authorId: user.id,
          mode: 'manual',
          src: item.src,
          caption: item.caption,
          publishedAt: state.now,
          expiresAt: state.now + 168 * HOUR_MS,
          location: draftLocation,
        };
        space.photos.unshift(newPhoto);
        settings.lastPublishedAt = state.now;
        settings.lastContentDigest = item.digest;
        settings.lastError = null;
        state.simEmptySpace = false;
        syncInspectorUI();
        closeSheet();
        showToast(`发布成功！照片将保留 7 天${draftLocation ? ' · 已同步至地图' : ''}`);
        render();
      });
    }

    renderPreview();
  }

  /* ------------------------------------------------------------------------
     Share Settings Sheet (FR-004–FR-013, FR-018, FR-022)
     ------------------------------------------------------------------------ */

  function openShareSettingsSheet() {
    const space = getActiveSpace();
    const user = getCurrentUser();
    if (!space) return;
    const settings = getUserSettings(space, user.id);

    function renderSettings() {
      const eligible = isShareEligible(settings);
      const nextAt = getNextShareAt(settings);
      const candidates = getDeduplicatedAutoCandidates(settings.selectedAlbumIds);

      openSheet(`
        <div class="sheet-panel">
          <div class="sheet-handle"></div>
          <div class="sheet-header">
            <div>
              <h3>我的分享设置</h3>
              <span class="list-row-sub">${escapeHtml(space.name)} · 仅影响本人（${escapeHtml(user.name)}）</span>
            </div>
            <button type="button" class="close-small-btn" id="set-close" aria-label="关闭">${ICONS.close}</button>
          </div>
          <div class="sheet-body">
            <!-- Mode Switcher -->
            <div class="segmented" role="tablist">
              <button type="button" role="tab" class="${settings.mode === 'manual' ? 'active' : ''}" id="tab-manual">手动自选</button>
              <button type="button" role="tab" class="${settings.mode === 'auto' ? 'active' : ''}" id="tab-auto">自动随机</button>
            </div>

            <!-- Quota Info -->
            <div class="list-card">
              <div class="list-row">
                <div class="list-row-text">
                  <span class="list-row-title">24 小时发布名额</span>
                  <span class="list-row-sub">
                    ${settings.lastPublishedAt ? `上次成功：${formatDateTime(settings.lastPublishedAt)}` : '尚未在此空间发布过照片'}
                  </span>
                </div>
                <span class="spec-badge">${eligible ? '当前可分享' : `${formatDuration(nextAt - state.now)}后`}</span>
              </div>
            </div>

            ${settings.mode === 'manual' ? `
              <div class="banner-box info">
                <span>手动模式下始终等待你主动选图，不会在后台自动随机代发。</span>
              </div>
              <button type="button" class="btn-primary" id="btn-set-pick" ${eligible ? '' : 'disabled'}>
                ${eligible ? '从手机相册选择今日照片' : `冷却中（${formatDuration(nextAt - state.now)}后可分享）`}
              </button>
            ` : `
              <!-- Auto Mode Controls -->
              <div class="list-card">
                <div class="list-row">
                  <div class="list-row-text">
                    <span class="list-row-title">暂停我的自动分享</span>
                    <span class="list-row-sub">暂停后不再抽图，既有照片与其他成员不受影响</span>
                  </div>
                  <button type="button" class="switch ${settings.paused ? 'on' : ''}" id="sw-pause" role="switch" aria-checked="${settings.paused}"></button>
                </div>

                <div class="list-row">
                  <div class="list-row-text">
                    <span class="list-row-title">自动共享照片拍摄位置</span>
                    <span class="list-row-sub">默认关闭；关闭时随机照片仅进时间线、不打点</span>
                  </div>
                  <button type="button" class="switch ${settings.autoLocation ? 'on' : ''}" id="sw-auto-loc" role="switch" aria-checked="${settings.autoLocation}"></button>
                </div>
              </div>

              <div>
                <div class="field-label-row" style="margin-bottom:8px;">
                  <span class="field-label">选择自动抽图相簿（可多选去重）</span>
                  <span class="field-counter">唯一候选 ${candidates.length} 张</span>
                </div>
                <div class="list-card">
                  ${DEVICE_ALBUMS.map((alb) => {
                    const checked = settings.selectedAlbumIds.includes(alb.id);
                    const isBad = alb.status === 'unavailable';
                    return `
                      <div class="list-row">
                        <div class="list-row-text">
                          <span class="list-row-title">${escapeHtml(alb.name)}</span>
                          <span class="list-row-sub ${isBad ? 'warn' : ''}">${escapeHtml(alb.statusLabel)}</span>
                        </div>
                        <button type="button" class="switch ${checked ? 'on' : ''}" data-alb-toggle="${alb.id}" role="switch" aria-checked="${checked}"></button>
                      </div>
                    `;
                  }).join('')}
                </div>
                <p class="field-helper" style="margin-top:8px;">
                  仅抽取所选相簿内已授权的可读静态图片，多相簿重复照片自动去重，并排除上次在本空间分享的同一张；不会删除手机原图。
                </p>
              </div>

              <button type="button" class="btn-primary" id="btn-run-auto-now" ${(!eligible || settings.paused) ? 'disabled' : ''}>
                ${ICONS.shuffle}
                ${settings.paused ? '已暂停自动分享' : (eligible ? '立即执行本轮自动抽图' : `冷却中（${formatDuration(nextAt - state.now)}后）`)}
              </button>
            `}
          </div>
        </div>
      `);

      document.getElementById('set-close').addEventListener('click', closeSheet);

      document.getElementById('tab-manual').addEventListener('click', () => {
        settings.mode = 'manual';
        showToast('已切换为手动自选（不改变既有 24h 冷却时间）');
        renderSettings();
        render();
      });

      document.getElementById('tab-auto').addEventListener('click', () => {
        if (!settings.autoConsented) {
          openConsentDialog(
            '开启自动随机分享',
            `开启后，系统将在满足 24 小时间隔且网络可用时，从你选中的手机相簿随机抽选 1 张静态照片发布到「${space.name}」（空间内 ${space.members.length} 位成员可见），照片保留 7 天（168 小时）后自动清除，手机原图不受影响。`,
            '确认开启自动分享',
            () => {
              settings.autoConsented = true;
              settings.mode = 'auto';
              if (settings.selectedAlbumIds.length === 0) {
                settings.selectedAlbumIds = ['alb_kyoto'];
              }
              if (isShareEligible(settings) && !settings.paused) {
                closeSheet();
                triggerAutoShare(space, user.id, '首次开启自动分享已立即随机上传 1 张');
              } else {
                showToast('已开启自动随机分享（原 24h 冷却时间不变）');
                renderSettings();
                render();
              }
            },
            () => renderSettings()
          );
        } else {
          settings.mode = 'auto';
          showToast('已切换为自动随机（不改变既有 24h 冷却时间）');
          renderSettings();
          render();
        }
      });

      const pickBtn = document.getElementById('btn-set-pick');
      if (pickBtn) pickBtn.addEventListener('click', openManualPickerSheet);

      const swPause = document.getElementById('sw-pause');
      if (swPause) {
        swPause.addEventListener('click', () => {
          settings.paused = !settings.paused;
          showToast(settings.paused ? '已暂停本人自动分享' : '已恢复自动分享（沿用原 24h 计时）');
          renderSettings();
          render();
        });
      }

      const swAutoLoc = document.getElementById('sw-auto-loc');
      if (swAutoLoc) {
        swAutoLoc.addEventListener('click', () => {
          if (!settings.autoLocation) {
            openConsentDialog(
              '开启自动位置共享',
              `开启后，后续自动随机分享的照片若包含拍摄位置（EXIF），将在「${space.name}」的地图页展示打点（空间成员可见，随照片保留 7 天）。不会读取你的实时位置。`,
              '同意并开启',
              () => {
                settings.autoLocation = true;
                showToast('已开启自动位置共享（仅作用于后续自动照片）');
                renderSettings();
              },
              () => renderSettings()
            );
          } else {
            settings.autoLocation = false;
            showToast('已关闭自动位置共享；已有照片位置可在详情中逐张移除');
            renderSettings();
          }
        });
      }

      sheetPortal.querySelectorAll('[data-alb-toggle]').forEach((btn) => {
        btn.addEventListener('click', () => {
          const aid = btn.dataset.albToggle;
          const idx = settings.selectedAlbumIds.indexOf(aid);
          if (idx >= 0) settings.selectedAlbumIds.splice(idx, 1);
          else settings.selectedAlbumIds.push(aid);
          renderSettings();
        });
      });

      const runNowBtn = document.getElementById('btn-run-auto-now');
      if (runNowBtn) {
        runNowBtn.addEventListener('click', () => {
          closeSheet();
          triggerAutoShare(space, user.id, '自动随机分享成功');
        });
      }
    }

    renderSettings();
  }

  function openConsentDialog(title, body, confirmText, onConfirm, onCancel) {
    openSheet(`
      <div class="sheet-panel">
        <div class="sheet-header">
          <h3>${escapeHtml(title)}</h3>
          <button type="button" class="close-small-btn" id="consent-cancel-x" aria-label="取消">${ICONS.close}</button>
        </div>
        <div class="sheet-body">
          <p class="screen-subtitle" style="margin:0;color:var(--text-primary);">${escapeHtml(body)}</p>
          <div class="btn-row" style="margin-top:8px;">
            <button type="button" class="btn-secondary" id="consent-cancel">暂不开启</button>
            <button type="button" class="btn-primary" id="consent-confirm">${escapeHtml(confirmText)}</button>
          </div>
        </div>
      </div>
    `, { centered: true });

    document.getElementById('consent-cancel-x').addEventListener('click', onCancel);
    document.getElementById('consent-cancel').addEventListener('click', onCancel);
    document.getElementById('consent-confirm').addEventListener('click', onConfirm);
  }

  /* ------------------------------------------------------------------------
     Space & Invite Management Sheet (FR-001, FR-019, FR-020)
     ------------------------------------------------------------------------ */

  function openSpaceSheet() {
    const user = getCurrentUser();
    if (!user) return;
    const accessible = getAccessibleSpaces();

    function renderSpaceManager() {
      const sp = getActiveSpace();
      const isOwner = sp && sp.ownerId === user.id;

      openSheet(`
        <div class="sheet-panel">
          <div class="sheet-handle"></div>
          <div class="sheet-header">
            <h3>私人空间与邀请</h3>
            <button type="button" class="close-small-btn" id="sp-close" aria-label="关闭">${ICONS.close}</button>
          </div>
          <div class="sheet-body">
            <!-- Spec 003 FR-001: 1-tap "我的" Entry immediately visible in Space Selector -->
            <div class="list-card">
              <button type="button" class="list-row space-profile-entry" id="btn-sp-open-profile" aria-label="打开我的页面">
                <div class="card-author">
                  <span class="avatar-dot ${user.avatarClass || ''}">${escapeHtml(user.initial)}</span>
                  <div class="list-row-text">
                    <span class="list-row-title">我的 · ${escapeHtml(user.name)}</span>
                    <span class="list-row-sub">${escapeHtml(user.email)}</span>
                  </div>
                </div>
                <span class="entry-chevron" aria-hidden="true">${ICONS.chevronRight}</span>
              </button>
            </div>

            <!-- Joined Spaces List -->
            <div>
              <span class="field-label" style="display:block;margin-bottom:8px;">已加入的空间（各空间名额与相簿设置独立）</span>
              <div class="list-card">
                ${accessible.length === 0 ? `
                  <div class="list-row"><span class="list-row-sub">当前未加入空间</span></div>
                ` : accessible.map((s) => {
                  const isAct = sp && s.id === sp.id;
                  const sValid = getValidPhotos(s).length;
                  const sRole = s.ownerId === user.id ? '创建者' : '成员';
                  return `
                    <button type="button" class="list-row" style="width:100%;text-align:left;" data-select-space="${s.id}">
                      <div class="list-row-text">
                        <span class="list-row-title">${escapeHtml(s.name)} ${isAct ? '· 当前' : ''}</span>
                        <span class="list-row-sub">${sRole} · ${s.members.length} 位成员 · 7 天内 ${sValid} 张</span>
                      </div>
                      ${isAct ? ICONS.check : ''}
                    </button>
                  `;
                }).join('')}
              </div>
            </div>

            ${sp ? `
              <!-- Current Space Invite & Members -->
              <div class="invite-box">
                <div class="status-card-top">
                  <span class="field-label">当前空间：${escapeHtml(sp.name)}</span>
                  <span class="spec-badge">${isOwner ? '创建者' : '普通成员'}</span>
                </div>
                <div style="font-size:12px;color:var(--text-secondary);">
                  成员：${sp.members.map((id) => escapeHtml(getUserById(id).name)).join('、')}
                </div>

                ${isOwner ? `
                  <div>
                    <span class="list-row-sub">邀请码（第 ${sp.inviteGeneration} 代）</span>
                    <div class="invite-code-display">${escapeHtml(sp.inviteCode)}</div>
                    <div class="invite-link-text">https://dailygallery.app/join/${escapeHtml(sp.inviteCode.toLowerCase())}</div>
                  </div>
                  <div class="btn-row">
                    <button type="button" class="btn-secondary" style="min-height:42px;font-size:13px;" id="btn-copy-invite">${ICONS.copy} 复制链接/码</button>
                    <button type="button" class="btn-secondary" style="min-height:42px;font-size:13px;" id="btn-reset-invite">${ICONS.refresh} 重置邀请</button>
                  </div>
                  <p class="field-helper">创建者首版不可直接退出自己创建的空间；重置邀请会使旧链接与旧码立即失效，不影响已有成员。</p>
                  <button type="button" class="btn-secondary" style="opacity:0.65;min-height:42px;font-size:13px;" id="btn-owner-leave-attempt">退出空间（创建者受限）</button>
                ` : `
                  <p class="field-helper">仅空间创建者可查看或重置邀请码。退出空间后将立即停止访问该空间，已分享照片保留至原 7 天到期。</p>
                  <button type="button" class="btn-danger-outline" id="btn-member-leave">退出「${escapeHtml(sp.name)}」</button>
                `}
              </div>
            ` : ''}

            <!-- Join Space by Invite Code -->
            <div class="list-card" style="padding:14px 16px;">
              <span class="field-label" style="display:block;margin-bottom:8px;">通过邀请码加入空间</span>
              <div style="display:flex;gap:8px;">
                <div class="input-shell" style="flex:1;min-height:46px;">
                  <input id="input-join-code" type="text" placeholder="输入邀请码，如 DG7K9M / FAM42H" style="text-transform:uppercase;" />
                </div>
                <button type="button" class="btn-compact-dark" id="btn-join-submit">加入</button>
              </div>
            </div>

            <!-- Create New Space -->
            <div class="list-card" style="padding:14px 16px;">
              <span class="field-label" style="display:block;margin-bottom:8px;">创建新的私人空间</span>
              <div style="display:flex;gap:8px;">
                <div class="input-shell" style="flex:1;min-height:46px;">
                  <input id="input-new-space" type="text" maxlength="24" placeholder="输入空间名称，如 东京秋游" />
                </div>
                <button type="button" class="btn-compact-dark" id="btn-create-space">创建</button>
              </div>
            </div>
          </div>
        </div>
      `);

      document.getElementById('sp-close').addEventListener('click', closeSheet);

      sheetPortal.querySelectorAll('[data-select-space]').forEach((btn) => {
        btn.addEventListener('click', () => {
          state.activeSpaceId = btn.dataset.selectSpace;
          resetCameraToSpaceLv19(getActiveSpace());
          closeSheet();
          render();
          showToast(`已切换到「${getActiveSpace().name}」`);
        });
      });

      const copyBtn = document.getElementById('btn-copy-invite');
      if (copyBtn) {
        copyBtn.addEventListener('click', () => {
          const text = `邀请你加入 Daily Gallery 空间「${sp.name}」，邀请码：${sp.inviteCode}，链接：https://dailygallery.app/join/${sp.inviteCode.toLowerCase()}`;
          if (navigator.clipboard && navigator.clipboard.writeText) {
            navigator.clipboard.writeText(text).catch(() => {});
          }
          showToast(`已复制邀请码 ${sp.inviteCode} 与邀请链接`);
        });
      }

      const resetBtn = document.getElementById('btn-reset-invite');
      if (resetBtn) {
        resetBtn.addEventListener('click', () => {
          sp.revokedCodes.push(sp.inviteCode);
          const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
          let nextCode = 'DG';
          for (let i = 0; i < 4; i++) nextCode += chars[Math.floor(Math.random() * chars.length)];
          sp.inviteCode = nextCode;
          sp.inviteGeneration += 1;
          showToast(`邀请已重置为 ${nextCode}，旧邀请码已立即失效`);
          renderSpaceManager();
        });
      }

      const ownerLeaveBtn = document.getElementById('btn-owner-leave-attempt');
      if (ownerLeaveBtn) {
        ownerLeaveBtn.addEventListener('click', () => {
          showToast('创建者不能直接退出自己创建的空间（首版不支持所有权转移）');
        });
      }

      const memberLeaveBtn = document.getElementById('btn-member-leave');
      if (memberLeaveBtn) {
        memberLeaveBtn.addEventListener('click', () => {
          sp.members = sp.members.filter((m) => m !== user.id);
          // Notice: sharingSettings[user.id] is preserved so re-joining does NOT reset 24h quota (FR-008)!
          closeSheet();
          showToast(`已退出「${sp.name}」：已分享照片仍按原 7 天有效期保留`);
          render();
        });
      }

      document.getElementById('btn-join-submit').addEventListener('click', () => {
        const rawCode = document.getElementById('input-join-code').value.trim().toUpperCase();
        if (!rawCode) {
          showToast('请输入邀请码');
          return;
        }
        const revokedHit = state.spaces.find((s) => s.revokedCodes.includes(rawCode));
        if (revokedHit) {
          showToast('该邀请码已被创建者重置失效，无法加入');
          return;
        }
        const target = state.spaces.find((s) => s.inviteCode === rawCode);
        if (!target) {
          showToast('邀请无效，请核对邀请码');
          return;
        }
        if (target.members.includes(user.id)) {
          state.activeSpaceId = target.id;
          closeSheet();
          showToast(`你已是「${target.name}」成员，已直接进入（不重复建立关系）`);
          render();
          return;
        }
        target.members.push(user.id);
        getUserSettings(target, user.id); // Does not auto-enable upload or location (US4-2)
        state.activeSpaceId = target.id;
        closeSheet();
        showToast(`已加入「${target.name}」，自动上传与位置共享默认保持关闭`);
        render();
      });

      document.getElementById('btn-create-space').addEventListener('click', () => {
        const name = document.getElementById('input-new-space').value.trim();
        if (!name) {
          showToast('请输入空间名称');
          return;
        }
        const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
        let code = 'SP';
        for (let i = 0; i < 4; i++) code += chars[Math.floor(Math.random() * chars.length)];
        const newSpace = {
          id: `sp_${Date.now()}`,
          name,
          ownerId: user.id,
          inviteCode: code,
          inviteGeneration: 1,
          revokedCodes: [],
          members: [user.id],
          sharingSettings: {},
          photos: [],
        };
        getUserSettings(newSpace, user.id);
        state.spaces.unshift(newSpace);
        state.activeSpaceId = newSpace.id;
        closeSheet();
        showToast(`已创建私人空间「${name}」，邀请码 ${code}`);
        render();
      });

      document.getElementById('btn-sp-open-profile').addEventListener('click', () => {
        const originView = state.currentView === 'map' ? 'map' : 'timeline';
        openProfileFrom({ view: originView, reopenSpaces: true });
      });
    }

    renderSpaceManager();
  }

  /* ------------------------------------------------------------------------
     Master Render & Prototype Inspector Bindings
     ------------------------------------------------------------------------ */

  function render() {
    appFrame.classList.toggle('large-text', state.simLargeText);
    const d = new Date(state.now);
    const hh = String(d.getHours()).padStart(2, '0');
    const mm = String(d.getMinutes()).padStart(2, '0');
    document.getElementById('status-time').textContent = `${hh}:${mm}`;
    document.getElementById('status-offline-badge').classList.toggle('hidden', !state.simOffline);
    document.getElementById('sim-clock-display').textContent = `模拟当前时间：${formatFullClock(state.now)}`;

    if (!state.auth.loggedIn && isProtectedView(state.currentView)) {
      state.currentView = 'login';
    }

    switch (state.currentView) {
      case 'login':
        renderLoginScreen();
        break;
      case 'register':
        renderRegisterScreen();
        break;
      case 'register_result':
        renderRegisterResultScreen();
        break;
      case 'profile':
        renderProfileScreen();
        break;
      case 'map':
        renderMapScreen();
        break;
      case 'timeline':
      default:
        renderTimelineScreen();
        break;
    }
  }

  function syncInspectorUI() {
    document.querySelectorAll('#nav-quick-chips .chip-btn').forEach((btn) => {
      btn.classList.toggle('active', btn.dataset.goto === state.currentView);
    });
    document.querySelectorAll('#role-switcher .role-btn').forEach((btn) => {
      btn.classList.toggle('active', state.auth.loggedIn && btn.dataset.role === state.activeRole);
    });

    const user = getCurrentUser();
    const roleHintEl = document.getElementById('role-hint');
    if (roleHintEl) {
      if (!user) {
        roleHintEl.textContent = '当前未登录：访问时间线、地球页或「我的」均会拦截至登录页（Spec 003 US1-4 / FR-005）。';
      } else if (state.activeRole === 'owner') {
        roleHintEl.textContent = '林夏（创建者）：可重置邀请、首版不可直接退出自建空间；支持点击右上角图标进入「我的」。';
      } else if (state.activeRole === 'member') {
        roleHintEl.textContent = '陈屿（普通成员）：当前可立即分享（自动模式）；可退出空间，支持从三处入口进入「我的」。';
      } else {
        roleHintEl.textContent = `当前账号：${user.name}（${user.email}）· 无需加入空间也可随时打开「我的」。`;
      }
    }

    const sessionStatusEl = document.getElementById('sim-session-status');
    if (sessionStatusEl) {
      sessionStatusEl.textContent = user
        ? `已登录：${user.name}（${user.email}）`
        : '未登录（本机已退出 · 其他设备会话保持在线）';
    }

    document.getElementById('sim-empty-space').checked = state.simEmptySpace;
    document.getElementById('sim-map-error').checked = state.simMapError;
    document.getElementById('sim-offline').checked = state.simOffline;
    document.getElementById('sim-large-text').checked = state.simLargeText;

    const longFieldsEl = document.getElementById('sim-profile-long');
    if (longFieldsEl) longFieldsEl.checked = state.simProfileLongFields;

    document.querySelectorAll('[data-profile-state]').forEach((btn) => {
      btn.classList.toggle('active', btn.dataset.profileState === state.simProfileState);
    });

    document.querySelectorAll('[data-reg-outcome]').forEach((btn) => {
      btn.classList.toggle('active', btn.dataset.regOutcome === state.simRegisterOutcome);
    });
  }

  function bindInspectorControls() {
    document.querySelectorAll('#nav-quick-chips .chip-btn').forEach((btn) => {
      btn.addEventListener('click', () => {
        const target = btn.dataset.goto;
        if (target === 'profile') {
          if (state.currentView === 'timeline' || state.currentView === 'map') {
            openProfileFrom({ view: state.currentView });
          } else {
            navigateTo('profile');
          }
          return;
        }
        navigateTo(target);
      });
    });

    document.querySelectorAll('#role-switcher .role-btn').forEach((btn) => {
      btn.addEventListener('click', () => {
        const roleKey = btn.dataset.role;
        const targetAcc = state.accounts.find((a) => a.roleKey === roleKey);
        if (!targetAcc) return;
        state.auth.sessionGeneration += 1;
        state.auth.loggedIn = true;
        state.auth.currentUserId = targetAcc.id;
        state.auth.loginEmail = targetAcc.email;
        state.activeRole = roleKey;
        mapCamera.selectedClusterKey = null;
        closeSheet();
        if (state.currentView === 'login' || state.currentView === 'register' || state.currentView === 'register_result') {
          state.currentView = 'timeline';
        }
        syncInspectorUI();
        render();
        showToast(`已切换账号为 ${targetAcc.name}`);
      });
    });

    document.querySelectorAll('[data-profile-state]').forEach((btn) => {
      btn.addEventListener('click', () => {
        state.simProfileState = btn.dataset.profileState;
        syncInspectorUI();
        if (state.currentView !== 'profile' && state.auth.loggedIn) {
          openProfileFrom({ view: state.currentView === 'map' ? 'map' : 'timeline' });
        } else {
          render();
        }
      });
    });

    document.querySelectorAll('[data-reg-outcome]').forEach((btn) => {
      btn.addEventListener('click', () => {
        state.simRegisterOutcome = btn.dataset.regOutcome;
        syncInspectorUI();
        if (state.currentView !== 'register') {
          navigateTo('register');
        }
      });
    });

    const longFieldsEl = document.getElementById('sim-profile-long');
    if (longFieldsEl) {
      longFieldsEl.addEventListener('change', (e) => {
        state.simProfileLongFields = e.target.checked;
        render();
      });
    }

    const restartBtn = document.getElementById('btn-sim-restart');
    if (restartBtn) {
      restartBtn.addEventListener('click', () => {
        // Simulate app process restart: memory passwords wiped, signed-out state stays signed out!
        clearEphemeralAuthSecrets();
        clearProfileRetryTimer();
        profileReturnContext = null;
        closeSheet();
        if (!state.auth.loggedIn) {
          state.currentView = 'login';
          showToast('模拟应用重启：未登录态保持停留在登录页，无旧账号资料或密码恢复');
        } else if (state.currentView === 'register') {
          showToast('模拟应用重启：注册页内存中的密码与确认密码已清空');
        } else {
          showToast('模拟应用重启：当前登录会话保持有效，内存暂存密码已清空');
        }
        syncInspectorUI();
        render();
      });
    }

    document.getElementById('btn-sim-24h').addEventListener('click', () => {
      state.now += 24 * HOUR_MS;
      const user = getCurrentUser();
      const space = getActiveSpace();
      const settings = user && space ? getUserSettings(space, user.id) : null;
      showToast('模拟时间快进 +24 小时：新一轮分享名额已就绪，昨日照片仍保留');
      // If user is in auto mode and unpaused, simulate auto scheduler!
      if (user && space && settings && settings.mode === 'auto' && !settings.paused && isShareEligible(settings)) {
        triggerAutoShare(space, user.id, '到达 24h 周期：已自动随机上传 1 张');
      } else {
        render();
      }
    });

    document.getElementById('btn-sim-168h').addEventListener('click', () => {
      const space = getActiveSpace();
      const before = space ? getValidPhotos(space).length : 0;
      state.now += 168 * HOUR_MS;
      const after = space ? getValidPhotos(space).length : 0;
      mapCamera.selectedClusterKey = null;
      closeSheet();
      render();
      showToast(`模拟时间快进 +168 小时：${before - after} 张满 7 天照片已从两页与详情移除`);
    });

    document.getElementById('btn-sim-reset').addEventListener('click', () => {
      clearProfileRetryTimer();
      clearEphemeralAuthSecrets();
      profileReturnContext = null;
      signingOutInFlight = false;
      state = createInitialState();
      resetCameraToSpaceLv19(getActiveSpace());
      closeSheet();
      syncInspectorUI();
      render();
      showToast('已恢复初始演示数据');
    });

    document.getElementById('sim-empty-space').addEventListener('change', (e) => {
      state.simEmptySpace = e.target.checked;
      mapCamera.selectedClusterKey = null;
      render();
    });

    document.getElementById('sim-map-error').addEventListener('change', (e) => {
      state.simMapError = e.target.checked;
      render();
    });

    document.getElementById('sim-offline').addEventListener('change', (e) => {
      const wasOffline = state.simOffline;
      state.simOffline = e.target.checked;
      if (wasOffline && !state.simOffline && state.pendingAutoOfflineMissed) {
        const user = getCurrentUser();
        const space = getActiveSpace();
        if (user && space) {
          triggerAutoShare(space, user.id, '离线恢复：仅补发当前 1 张（不补发多周期）');
          return;
        }
      }
      render();
    });

    document.getElementById('sim-large-text').addEventListener('change', (e) => {
      state.simLargeText = e.target.checked;
      render();
    });

    // Support Escape key (Android system back / keyboard accessibility per Spec 003 FR-008)
    document.addEventListener('keydown', (e) => {
      if (e.key !== 'Escape') return;
      if (!sheetPortal.classList.contains('hidden')) {
        closeSheet();
      } else if (state.currentView === 'profile') {
        closeProfile();
      } else if (state.currentView === 'register') {
        navigateTo('login');
      }
    });
  }

  // Expose read-only inspection & navigation helpers for verification scripts
  window.__dailyGalleryPrototype = {
    getState: () => state,
    getMapCamera: () => ({ ...mapCamera }),
    navigateTo,
    openProfileFrom,
    closeProfile,
    openSpaceSheet,
    openSignOutConfirmDialog,
  };

  // Boot (Default Earth page camera opens directly at Level 19 regional map)
  bindInspectorControls();
  resetCameraToSpaceLv19(getActiveSpace());
  syncInspectorUI();
  render();
})();
