package api

import (
	"bytes"
	"crypto/sha256"
	"encoding/json"
	"fmt"
	"image"
	"image/png"
	"net/http/httptest"
	"testing"
)

func TestPublishPhotoAndUpdateLocation(t *testing.T) {
	handler := New(nil).Handler()
	const space = "/v1/spaces/33333333-3333-4333-8333-333333333333"
	request := func(method, path, token string, body []byte, status int) []byte {
		t.Helper()
		req := httptest.NewRequest(method, space+path, bytes.NewReader(body))
		req.Header.Set("Authorization", "Bearer "+token)
		req.Header.Set("Idempotency-Key", "test-publish")
		rec := httptest.NewRecorder()
		handler.ServeHTTP(rec, req)
		if rec.Code != status {
			t.Fatalf("%s %s = %d, want %d: %s", method, path, rec.Code, status, rec.Body.String())
		}
		return rec.Body.Bytes()
	}

	var encoded bytes.Buffer
	if err := png.Encode(&encoded, image.NewRGBA(image.Rect(0, 0, 4, 3))); err != nil {
		t.Fatal(err)
	}
	secretMetadata := []byte("private image metadata")
	raw := append(encoded.Bytes(), secretMetadata...)
	input := fmt.Appendf(nil, `{"mode":"manual","settings_revision":1,"source_content_digest":"%x"}`, sha256.Sum256(raw))
	var ticket struct {
		ID string `json:"attempt_id"`
	}
	if err := json.Unmarshal(request("POST", "/attempts", "dev-alice", input, 200), &ticket); err != nil {
		t.Fatal(err)
	}
	attempt := "/attempts/" + ticket.ID
	request("PUT", attempt+"/content", "dev-bob", raw, 404)
	request("PUT", attempt+"/content", "dev-alice", raw, 204)
	location := []byte(`{"expected_revision":1,"location":{"lat":31.23,"lng":121.47,"source":"manual"}}`)
	var photo photoProjection
	if err := json.Unmarshal(request("POST", attempt+"/complete", "dev-alice", location, 201), &photo); err != nil {
		t.Fatal(err)
	}
	if photo.Location == nil || photo.Width != 4 || photo.Height != 3 {
		t.Fatalf("unexpected photo: %+v", photo)
	}
	request("POST", attempt+"/complete", "dev-alice", location, 200)
	path := "/photos/" + photo.ID
	content := request("GET", path+"/media", "dev-bob", nil, 200)
	if bytes.Contains(content, secretMetadata) {
		t.Fatal("media retains original metadata")
	}

	mapPath := "/map-photos?bbox=-180,-90,180,90"
	if content := request("GET", mapPath, "dev-bob", nil, 200); !bytes.Contains(content, []byte(photo.ID)) {
		t.Fatalf("located photo missing from map: %s", content)
	}
	remove := []byte(`{"expected_version":1,"location":null}`)
	request("PATCH", path+"/location", "dev-bob", remove, 403)
	content = request("PATCH", path+"/location", "dev-alice", remove, 200)
	if !bytes.Contains(content, []byte(`"location":null`)) {
		t.Fatalf("photo still has location: %s", content)
	}
	request("PATCH", path+"/location", "dev-alice", remove, 409)
	if content := request("GET", mapPath, "dev-bob", nil, 200); bytes.Contains(content, []byte(photo.ID)) {
		t.Fatalf("unlocated photo remains on map: %s", content)
	}
	content = request("GET", "/sharing", "dev-alice", nil, 200)
	if !bytes.Contains(content, []byte(photo.ID)) || bytes.Contains(content, []byte(`"next_share_at":null`)) {
		t.Fatalf("quota not updated after publishing: %s", content)
	}
}
