package metadata

import "os"

// metadataArgs hängt cookies.txt an den Metadaten-Abruf an, falls vorhanden.
// Upstream ruft `yt-dlp URL -J` ohne Cookies auf, dadurch scheitern
// altersbeschränkte Videos schon vor dem eigentlichen Download.
func metadataArgs(url string) []string {
	args := []string{url, "-J"}
	if st, err := os.Stat("cookies.txt"); err == nil && st.Size() > 0 {
		args = append(args, "--cookies", "cookies.txt")
	}
	return args
}
