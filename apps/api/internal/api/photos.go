package api

import (
	"encoding/json"
	"net/http"
	"sort"
	"strconv"
	"strings"
	"time"
)

type photoLocation struct {
	Latitude  *float64 `json:"lat"`
	Longitude *float64 `json:"lng"`
	Source    string   `json:"source"`
}

func (p *photoLocation) valid() bool {
	return p == nil || (p.Latitude != nil && *p.Latitude >= -90 && *p.Latitude <= 90 &&
		p.Longitude != nil && *p.Longitude >= -180 && *p.Longitude <= 180 &&
		(p.Source == "manual" || p.Source == "exif"))
}

type photoProjection struct {
	ID            string         `json:"id"`
	SpaceID       string         `json:"space_id"`
	Author        Member         `json:"author"`
	Mode          string         `json:"mode"`
	PublishedAt   time.Time      `json:"published_at"`
	ExpiresAt     time.Time      `json:"expires_at"`
	Width         int            `json:"width"`
	Height        int            `json:"height"`
	Version       int            `json:"version"`
	MediaPath     string         `json:"media_path"`
	ThumbnailPath string         `json:"thumbnail_path"`
	Location      *photoLocation `json:"location"`
}

type storedPhoto struct {
	photoProjection
	content []byte
}

func (b *Backend) listPhotos(w http.ResponseWriter, r *http.Request) {
	b.photoList(w, r, false)
}

func (b *Backend) mapPhotos(w http.ResponseWriter, r *http.Request) {
	b.photoList(w, r, true)
}

func (b *Backend) photoList(w http.ResponseWriter, r *http.Request, located bool) {
	user, _ := userFromContext(r.Context())
	space := r.PathValue("space")
	query := r.URL.Query()
	limit, _ := strconv.Atoi(query.Get("limit"))
	if limit < 1 || limit > 100 {
		limit = 30
	}
	bounds := [4]float64{-180, -90, 180, 90}
	if bbox := query.Get("bbox"); located && bbox != "" {
		parts := strings.Split(bbox, ",")
		if len(parts) != len(bounds) {
			writeError(w, http.StatusBadRequest, "INVALID_BBOX", "bbox requires west,south,east,north")
			return
		}
		for i, part := range parts {
			value, err := strconv.ParseFloat(part, 64)
			if max := float64(180 - 90*(i%2)); err != nil || !(value >= -max && value <= max) {
				writeError(w, http.StatusBadRequest, "INVALID_BBOX", "invalid bbox coordinate")
				return
			}
			bounds[i] = value
		}
	}
	b.mu.RLock()
	defer b.mu.RUnlock()
	if !b.isMemberLocked(space, user.ID) {
		writeError(w, http.StatusNotFound, "SPACE_NOT_FOUND", "space not found")
		return
	}

	items := make([]photoProjection, 0)
	now := b.now()
	for _, photo := range b.photos {
		if photo.SpaceID != space || !now.Before(photo.ExpiresAt) {
			continue
		}
		if located {
			if photo.Location == nil {
				continue
			}
			lat, lng := *photo.Location.Latitude, *photo.Location.Longitude
			inLongitude := lng >= bounds[0] && lng <= bounds[2]
			if bounds[0] > bounds[2] {
				inLongitude = lng >= bounds[0] || lng <= bounds[2]
			}
			if !inLongitude || lat < bounds[1] || lat > bounds[3] {
				continue
			}
		}
		items = append(items, photo.photoProjection)
	}
	sort.Slice(items, func(i, j int) bool {
		if items[i].PublishedAt.Equal(items[j].PublishedAt) {
			return items[i].ID > items[j].ID
		}
		return items[i].PublishedAt.After(items[j].PublishedAt)
	})
	if cursor := query.Get("cursor"); cursor != "" {
		for i, photo := range items {
			if photo.ID == cursor {
				items = items[i+1:]
				break
			}
		}
	}
	var next any
	if len(items) > limit {
		items = items[:limit]
		next = items[len(items)-1].ID
	}
	writeJSON(w, http.StatusOK, map[string]any{"items": items, "next_cursor": next})
}

func (b *Backend) visiblePhotoLocked(r *http.Request) (storedPhoto, bool) {
	user, _ := userFromContext(r.Context())
	space := r.PathValue("space")
	photo, ok := b.photos[r.PathValue("photo")]
	return photo, ok && photo.SpaceID == space && b.now().Before(photo.ExpiresAt) &&
		b.isMemberLocked(space, user.ID)
}

func (b *Backend) getPhoto(w http.ResponseWriter, r *http.Request) {
	b.mu.RLock()
	photo, ok := b.visiblePhotoLocked(r)
	b.mu.RUnlock()
	if !ok {
		writeError(w, http.StatusNotFound, "PHOTO_NOT_FOUND", "photo not found")
		return
	}
	writeJSON(w, http.StatusOK, photo.photoProjection)
}

func (b *Backend) photoMedia(w http.ResponseWriter, r *http.Request) {
	b.mu.RLock()
	photo, ok := b.visiblePhotoLocked(r)
	b.mu.RUnlock()
	if !ok {
		writeError(w, http.StatusNotFound, "PHOTO_NOT_FOUND", "photo not found")
		return
	}
	w.Header().Set("Content-Type", "image/jpeg")
	w.Header().Set("Cache-Control", "private, no-store")
	_, _ = w.Write(photo.content)
}

func (b *Backend) patchPhotoLocation(w http.ResponseWriter, r *http.Request) {
	user, _ := userFromContext(r.Context())
	var body struct {
		Version  int            `json:"expected_version"`
		Location *photoLocation `json:"location"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 8<<10)).Decode(&body); err != nil || !body.Location.valid() {
		writeError(w, http.StatusBadRequest, "INVALID_LOCATION", "invalid location")
		return
	}

	b.mu.Lock()
	defer b.mu.Unlock()
	photo, ok := b.visiblePhotoLocked(r)
	switch {
	case !ok:
		writeError(w, http.StatusNotFound, "PHOTO_NOT_FOUND", "photo not found")
	case photo.Author.ID != user.ID:
		writeError(w, http.StatusForbidden, "FORBIDDEN", "only the author can edit location")
	case photo.Version != body.Version:
		writeError(w, http.StatusConflict, "PHOTO_CHANGED", "photo was edited elsewhere")
	default:
		photo.Location = body.Location
		photo.Version++
		b.photos[photo.ID] = photo
		writeJSON(w, http.StatusOK, photo.photoProjection)
	}
}
