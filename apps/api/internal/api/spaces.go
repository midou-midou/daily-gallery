package api

import (
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"net/http"
	"strings"
	"time"
)

// Space is the minimal private-space projection used by the mobile controls.
type Space struct {
	ID        string `json:"id"`
	Name      string `json:"name"`
	OwnerID   string `json:"owner_id"`
	CreatedAt string `json:"created_at"`
}

type Member struct {
	ID          string `json:"id"`
	DisplayName string `json:"display_name"`
	Role        string `json:"role"`
}

type SharingState struct {
	SpaceID           string `json:"space_id"`
	Mode              string `json:"mode"`
	Paused            bool   `json:"paused"`
	AutoLocation      bool   `json:"auto_location"`
	Revision          int    `json:"revision"`
	LastPublishedAt   any    `json:"last_published_at"`
	NextShareAt       any    `json:"next_share_at"`
	LatestPhotoID     any    `json:"latest_photo_id"`
	LastError         any    `json:"last_error"`
	LastContentDigest any    `json:"last_content_digest"`
}

const inviteLinkPrefix = "https://dailygallery.app/join/"

type Invite struct {
	Code       string `json:"code"`
	Link       string `json:"link"`
	Generation int    `json:"generation"`
}

func (b *Backend) listSpaces(w http.ResponseWriter, r *http.Request) {
	user, _ := userFromContext(r.Context())
	b.mu.RLock()
	defer b.mu.RUnlock()
	items := make([]Space, 0)
	for _, space := range b.spaces {
		if b.isMemberLocked(space.ID, user.ID) {
			items = append(items, space)
		}
	}
	writeJSON(w, http.StatusOK, map[string]any{"items": items})
}

func (b *Backend) createSpace(w http.ResponseWriter, r *http.Request) {
	user, _ := userFromContext(r.Context())
	var body struct {
		Name string `json:"name"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 8<<10)).Decode(&body); err != nil {
		writeError(w, http.StatusBadRequest, "INVALID_JSON", "request body must be JSON")
		return
	}
	name := strings.TrimSpace(body.Name)
	if name == "" || len([]rune(name)) > 80 {
		writeError(w, http.StatusUnprocessableEntity, "INVALID_NAME", "name must be 1-80 characters")
		return
	}
	space := Space{
		ID:        newID(),
		Name:      name,
		OwnerID:   user.ID,
		CreatedAt: b.now().UTC().Format(time.RFC3339),
	}
	invite, err := newInvite(1)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "INVITE_UNAVAILABLE", "unable to create invite")
		return
	}
	b.mu.Lock()
	b.invites[space.ID] = invite
	b.spaces[space.ID] = space
	b.members[space.ID] = []Member{{ID: user.ID, DisplayName: user.DisplayName, Role: "owner"}}
	b.sharing[space.ID+"/"+user.ID] = SharingState{SpaceID: space.ID, Mode: "manual", Revision: 1}
	b.mu.Unlock()
	writeJSON(w, http.StatusCreated, space)
}

func (b *Backend) listMembers(w http.ResponseWriter, r *http.Request) {
	user, _ := userFromContext(r.Context())
	spaceID := r.PathValue("space")
	b.mu.RLock()
	defer b.mu.RUnlock()
	if !b.isMemberLocked(spaceID, user.ID) {
		writeError(w, http.StatusNotFound, "SPACE_NOT_FOUND", "space not found")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"items": b.members[spaceID]})
}

func (b *Backend) leaveSpace(w http.ResponseWriter, r *http.Request) {
	user, _ := userFromContext(r.Context())
	spaceID := r.PathValue("space")
	b.mu.Lock()
	defer b.mu.Unlock()
	if b.isOwnerLocked(spaceID, user.ID) {
		writeError(w, http.StatusForbidden, "OWNER_CANNOT_LEAVE", "the owner cannot leave this space")
		return
	}
	for i, member := range b.members[spaceID] {
		if member.ID == user.ID {
			b.members[spaceID] = append(b.members[spaceID][:i], b.members[spaceID][i+1:]...)
			break
		}
	}
	writeJSON(w, http.StatusOK, map[string]any{"left": true})
}

func (b *Backend) getSharing(w http.ResponseWriter, r *http.Request) {
	user, _ := userFromContext(r.Context())
	spaceID := r.PathValue("space")
	b.mu.RLock()
	defer b.mu.RUnlock()
	if !b.isMemberLocked(spaceID, user.ID) {
		writeError(w, http.StatusNotFound, "SPACE_NOT_FOUND", "space not found")
		return
	}
	state, ok := b.sharing[spaceID+"/"+user.ID]
	if !ok {
		state = SharingState{SpaceID: spaceID, Mode: "manual", Revision: 1}
	}
	writeJSON(w, http.StatusOK, state)
}

func (b *Backend) patchSharing(w http.ResponseWriter, r *http.Request) {
	user, _ := userFromContext(r.Context())
	spaceID := r.PathValue("space")
	var body struct {
		ExpectedRevision int     `json:"expected_revision"`
		Mode             *string `json:"mode"`
		Paused           *bool   `json:"paused"`
		AutoLocation     *bool   `json:"auto_location"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 8<<10)).Decode(&body); err != nil {
		writeError(w, http.StatusBadRequest, "INVALID_JSON", "request body must be JSON")
		return
	}
	if body.Mode != nil && *body.Mode != "manual" && *body.Mode != "automatic" {
		writeError(w, http.StatusUnprocessableEntity, "INVALID_MODE", "mode must be manual or automatic")
		return
	}
	b.mu.Lock()
	defer b.mu.Unlock()
	if !b.isMemberLocked(spaceID, user.ID) {
		writeError(w, http.StatusNotFound, "SPACE_NOT_FOUND", "space not found")
		return
	}
	key := spaceID + "/" + user.ID
	state := b.sharing[key]
	if state.SpaceID == "" {
		state = SharingState{SpaceID: spaceID, Mode: "manual", Revision: 1}
	}
	if body.ExpectedRevision != state.Revision {
		writeError(w, http.StatusConflict, "SETTINGS_CHANGED", "sharing settings changed elsewhere")
		return
	}
	if body.Mode != nil {
		state.Mode = *body.Mode
	}
	if body.Paused != nil {
		state.Paused = *body.Paused
	}
	if body.AutoLocation != nil {
		state.AutoLocation = *body.AutoLocation
	}
	state.Revision++
	b.sharing[key] = state
	writeJSON(w, http.StatusOK, state)
}

func (b *Backend) getInvite(w http.ResponseWriter, r *http.Request) {
	user, _ := userFromContext(r.Context())
	spaceID := r.PathValue("space")
	b.mu.RLock()
	defer b.mu.RUnlock()
	if !b.isOwnerLocked(spaceID, user.ID) {
		writeError(w, http.StatusForbidden, "FORBIDDEN", "only the owner can read the invite")
		return
	}
	writeJSON(w, http.StatusOK, b.invites[spaceID])
}

func (b *Backend) resetInvite(w http.ResponseWriter, r *http.Request) {
	user, _ := userFromContext(r.Context())
	spaceID := r.PathValue("space")
	b.mu.Lock()
	defer b.mu.Unlock()
	if !b.isOwnerLocked(spaceID, user.ID) {
		writeError(w, http.StatusForbidden, "FORBIDDEN", "only the owner can reset the invite")
		return
	}
	invite, err := newInvite(b.invites[spaceID].Generation + 1)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "INVITE_UNAVAILABLE", "unable to reset invite")
		return
	}
	b.invites[spaceID] = invite
	writeJSON(w, http.StatusCreated, invite)
}

func newInvite(generation int) (Invite, error) {
	var random [24]byte
	if _, err := rand.Read(random[:]); err != nil {
		return Invite{}, err
	}
	return Invite{
		Code:       strings.ToUpper(hex.EncodeToString(random[:4])),
		Link:       inviteLinkPrefix + hex.EncodeToString(random[4:]),
		Generation: generation,
	}, nil
}

func (b *Backend) join(w http.ResponseWriter, r *http.Request) {
	user, _ := userFromContext(r.Context())
	var body struct {
		Code  string `json:"code"`
		Token string `json:"token"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 8<<10)).Decode(&body); err != nil {
		writeError(w, http.StatusBadRequest, "INVALID_JSON", "request body must be JSON")
		return
	}
	b.mu.Lock()
	defer b.mu.Unlock()
	code := strings.ToUpper(strings.TrimSpace(body.Code))
	for spaceID, invite := range b.invites {
		if !((body.Token != "" && invite.Link == inviteLinkPrefix+body.Token) ||
			(body.Token == "" && code != "" && invite.Code == code)) {
			continue
		}
		if !b.isMemberLocked(spaceID, user.ID) {
			b.members[spaceID] = append(b.members[spaceID], Member{
				ID: user.ID, DisplayName: user.DisplayName, Role: "member",
			})
		}
		writeJSON(w, http.StatusOK, map[string]any{"user_id": user.ID, "joined": true, "space": b.spaces[spaceID]})
		return
	}
	writeError(w, http.StatusNotFound, "INVITE_INVALID", "invite is invalid or expired")
}

func (b *Backend) isMemberLocked(spaceID, userID string) bool {
	for _, member := range b.members[spaceID] {
		if member.ID == userID {
			return true
		}
	}
	return false
}

func (b *Backend) isOwnerLocked(spaceID, userID string) bool {
	space, ok := b.spaces[spaceID]
	return ok && space.OwnerID == userID
}

func newID() string {
	return "space-" + strconvFormat(uint64(timeNowUnixNano()))
}

func timeNowUnixNano() int64 {
	return timeNow().UnixNano()
}

func timeNow() time.Time {
	return time.Now()
}
