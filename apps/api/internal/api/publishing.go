package api

import (
	"bytes"
	"crypto/rand"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"image"
	_ "image/gif"
	"image/jpeg"
	_ "image/png"
	"io"
	"net/http"
	"time"
)

const maxPhotoBytes = 20 << 20

type shareAttempt struct {
	id, spaceID, userID, key, mode, digest string
	revision, width, height                int
	expires                                time.Time
	content                                []byte
	photoID                                string
}

func (b *Backend) sharingStateLocked(space, user string) SharingState {
	if state, ok := b.sharing[space+"/"+user]; ok {
		return state
	}
	return SharingState{SpaceID: space, Mode: "manual", Revision: 1}
}

func (b *Backend) canPublish(w http.ResponseWriter, state SharingState, mode string, revision int) bool {
	switch {
	case state.Revision != revision || state.Mode != mode:
		writeError(w, http.StatusConflict, "SETTINGS_CHANGED", "sharing settings changed elsewhere")
	case state.Paused:
		writeError(w, http.StatusConflict, "SHARING_PAUSED", "sharing is paused")
	default:
		next, _ := state.NextShareAt.(time.Time)
		if next.IsZero() || !b.now().Before(next) {
			return true
		}
		writeError(w, http.StatusConflict, "NEXT_SHARE_NOT_READY", "the 24 hour sharing quota is unavailable")
	}
	return false
}

func (b *Backend) beginAttempt(w http.ResponseWriter, r *http.Request) {
	user, _ := userFromContext(r.Context())
	space := r.PathValue("space")
	key := r.Header.Get("Idempotency-Key")
	var body struct {
		Mode     string `json:"mode"`
		Revision int    `json:"settings_revision"`
		Digest   string `json:"source_content_digest"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 8<<10)).Decode(&body); err != nil {
		writeError(w, http.StatusBadRequest, "INVALID_JSON", "invalid sharing attempt")
		return
	}
	digest, err := hex.DecodeString(body.Digest)
	if err != nil || len(digest) != sha256.Size || len(key) < 8 || len(key) > 128 {
		writeError(w, http.StatusBadRequest, "INVALID_ATTEMPT", "invalid checksum or idempotency key")
		return
	}
	body.Digest = hex.EncodeToString(digest)

	b.mu.Lock()
	defer b.mu.Unlock()
	if !b.isMemberLocked(space, user.ID) {
		writeError(w, http.StatusNotFound, "SPACE_NOT_FOUND", "space not found")
		return
	}
	now := b.now().UTC()
	for id, attempt := range b.attempts {
		if !now.Before(attempt.expires) {
			delete(b.attempts, id)
		}
	}
	for id, photo := range b.photos {
		if !now.Before(photo.ExpiresAt) {
			delete(b.photos, id)
		}
	}
	for _, attempt := range b.attempts {
		if attempt.spaceID != space || attempt.userID != user.ID || attempt.key != key {
			continue
		}
		if attempt.digest != body.Digest || attempt.revision != body.Revision || attempt.mode != body.Mode {
			writeError(w, http.StatusConflict, "ATTEMPT_CHANGED", "idempotency key already used")
			return
		}
		writeAttempt(w, attempt, true)
		return
	}
	if !b.canPublish(w, b.sharingStateLocked(space, user.ID), body.Mode, body.Revision) {
		return
	}
	attempt := &shareAttempt{
		id: rand.Text(), spaceID: space, userID: user.ID, key: key, mode: body.Mode,
		digest: body.Digest, revision: body.Revision, expires: now.Add(time.Hour),
	}
	b.attempts[attempt.id] = attempt
	writeAttempt(w, attempt, false)
}

func writeAttempt(w http.ResponseWriter, attempt *shareAttempt, replayed bool) {
	writeJSON(w, http.StatusOK, map[string]any{
		"attempt_id": attempt.id,
		"upload_url": "/v1/spaces/" + attempt.spaceID + "/attempts/" + attempt.id + "/content",
		"expires_at": attempt.expires,
		"replayed":   replayed,
	})
}

func (b *Backend) ownedAttemptLocked(r *http.Request) *shareAttempt {
	user, _ := userFromContext(r.Context())
	space := r.PathValue("space")
	attempt := b.attempts[r.PathValue("attempt")]
	if attempt == nil || attempt.spaceID != space || attempt.userID != user.ID ||
		!b.now().Before(attempt.expires) || !b.isMemberLocked(space, user.ID) {
		return nil
	}
	return attempt
}

func (b *Backend) uploadPhoto(w http.ResponseWriter, r *http.Request) {
	b.mu.RLock()
	attempt := b.ownedAttemptLocked(r)
	b.mu.RUnlock()
	if attempt == nil {
		writeError(w, http.StatusNotFound, "ATTEMPT_NOT_FOUND", "sharing attempt not found")
		return
	}
	raw, err := io.ReadAll(http.MaxBytesReader(w, r.Body, maxPhotoBytes))
	if err != nil {
		writeError(w, http.StatusRequestEntityTooLarge, "PHOTO_TOO_LARGE", "photo must be at most 20 MiB")
		return
	}
	sum := sha256.Sum256(raw)
	if hex.EncodeToString(sum[:]) != attempt.digest {
		writeError(w, http.StatusBadRequest, "CHECKSUM_MISMATCH", "uploaded content does not match its checksum")
		return
	}
	config, _, err := image.DecodeConfig(bytes.NewReader(raw))
	if err != nil || config.Width < 1 || config.Height < 1 ||
		config.Width > 50_000_000/config.Height {
		writeError(w, http.StatusUnprocessableEntity, "INVALID_PHOTO", "expected a JPEG, PNG, or GIF up to 50 megapixels")
		return
	}
	pixels, _, err := image.Decode(bytes.NewReader(raw))
	if err != nil {
		writeError(w, http.StatusUnprocessableEntity, "INVALID_PHOTO", "unable to decode photo")
		return
	}
	var cleaned bytes.Buffer
	if err := jpeg.Encode(&cleaned, pixels, &jpeg.Options{Quality: 88}); err != nil {
		writeError(w, http.StatusUnprocessableEntity, "INVALID_PHOTO", "unable to encode photo")
		return
	}
	if cleaned.Len() > maxPhotoBytes {
		writeError(w, http.StatusRequestEntityTooLarge, "PHOTO_TOO_LARGE", "encoded photo must be at most 20 MiB")
		return
	}

	b.mu.Lock()
	defer b.mu.Unlock()
	attempt = b.ownedAttemptLocked(r)
	if attempt == nil {
		writeError(w, http.StatusNotFound, "ATTEMPT_NOT_FOUND", "sharing attempt not found")
		return
	}
	if attempt.photoID == "" {
		attempt.content = cleaned.Bytes()
		attempt.width, attempt.height = config.Width, config.Height
	}
	w.WriteHeader(http.StatusNoContent)
}

func (b *Backend) completeAttempt(w http.ResponseWriter, r *http.Request) {
	user, _ := userFromContext(r.Context())
	var body struct {
		Revision int            `json:"expected_revision"`
		Location *photoLocation `json:"location"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 8<<10)).Decode(&body); err != nil || !body.Location.valid() {
		writeError(w, http.StatusBadRequest, "INVALID_LOCATION", "invalid location")
		return
	}

	b.mu.Lock()
	defer b.mu.Unlock()
	attempt := b.ownedAttemptLocked(r)
	if attempt == nil {
		writeError(w, http.StatusNotFound, "ATTEMPT_NOT_FOUND", "sharing attempt not found")
		return
	}
	if attempt.photoID != "" {
		writeJSON(w, http.StatusOK, b.photos[attempt.photoID].photoProjection)
		return
	}
	if attempt.content == nil || body.Revision != attempt.revision {
		writeError(w, http.StatusConflict, "ATTEMPT_NOT_READY", "upload missing or sharing revision changed")
		return
	}
	state := b.sharingStateLocked(attempt.spaceID, user.ID)
	if !b.canPublish(w, state, attempt.mode, attempt.revision) {
		return
	}
	if attempt.mode == "automatic" && !state.AutoLocation {
		body.Location = nil
	}
	now := b.now().UTC()
	id := rand.Text()
	path := "/v1/spaces/" + attempt.spaceID + "/photos/" + id + "/media"
	photo := photoProjection{
		ID: id, SpaceID: attempt.spaceID, Author: Member{ID: user.ID, DisplayName: user.DisplayName},
		Mode: attempt.mode, PublishedAt: now, ExpiresAt: now.Add(168 * time.Hour),
		Width: attempt.width, Height: attempt.height, Version: 1,
		MediaPath: path, ThumbnailPath: path + "?variant=thumbnail", Location: body.Location,
	}
	b.photos[id] = storedPhoto{photoProjection: photo, content: attempt.content}
	attempt.photoID, attempt.content = id, nil
	state.LastPublishedAt = now
	state.NextShareAt = now.Add(24 * time.Hour)
	state.LatestPhotoID = id
	state.LastContentDigest = attempt.digest
	b.sharing[attempt.spaceID+"/"+user.ID] = state
	writeJSON(w, http.StatusCreated, photo)
}

func (b *Backend) cancelAttempt(w http.ResponseWriter, r *http.Request) {
	b.mu.Lock()
	defer b.mu.Unlock()
	if attempt := b.ownedAttemptLocked(r); attempt != nil && attempt.photoID == "" {
		delete(b.attempts, attempt.id)
	}
	w.WriteHeader(http.StatusNoContent)
}
