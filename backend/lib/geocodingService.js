/**
 * Geocoding service — converts a free-text address to "lat,lng" via Nominatim.
 *
 * Design: backend/lib/geocodingService.js
 * Requirements: 3a.1, 3a.2, 3a.3, 3a.6, 3a.7
 */

const axios = require('axios');

/** In-memory cache: address string → "lat,lng" string or null */
const geocodingCache = new Map();

const NOMINATIM_URL = 'https://nominatim.openstreetmap.org/search';
const USER_AGENT = 'LocalStoreDeliveryApp/1.0';

/**
 * Geocode a free-text address to a "latitude,longitude" string.
 *
 * - Returns a "lat,lng" string on success.
 * - Returns null if Nominatim returns no results or if any error occurs.
 * - Caches results (including null) keyed by the exact address string.
 * - Never throws; errors are logged and swallowed.
 *
 * @param {string} address - The delivery address to geocode.
 * @returns {Promise<string|null>}
 */
async function geocodeAddress(address) {
  // Requirement 3a.5 — return cached value without calling Nominatim
  if (geocodingCache.has(address)) {
    return geocodingCache.get(address);
  }

  let result = null;

  try {
    // Requirement 3a.1 — call Nominatim with q, format=json, limit=1
    // Requirement 3a.3 — set User-Agent header
    const response = await axios.get(NOMINATIM_URL, {
      params: {
        q: address,
        format: 'json',
        limit: 1,
      },
      headers: {
        'User-Agent': USER_AGENT,
      },
    });

    const data = response.data;

    if (Array.isArray(data) && data.length > 0) {
      // Requirement 3a.2 — use lat and lon from first result
      const { lat, lon } = data[0];
      result = `${lat},${lon}`;
    }
    // Requirement 3a.6 — empty array → result stays null
  } catch (err) {
    // Requirement 3a.7 — log error, never propagate, return null
    console.error(`[geocodingService] Failed to geocode address "${address}":`, err.message);
    result = null;
  }

  // Requirement 3a.4 — cache result (including null for unresolvable addresses)
  geocodingCache.set(address, result);

  return result;
}

module.exports = { geocodeAddress, geocodingCache };
