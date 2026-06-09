const express = require('express');
const axios = require('axios');
const { requireAuth } = require('../middleware/authMiddleware');

const router = express.Router();

// Regex: matches "decimal,decimal" e.g. "12.9716,77.5946" or "-33.8688,151.2093"
const COORD_PATTERN = /^-?\d+(\.\d+)?,-?\d+(\.\d+)?$/;

/**
 * Parse a "lat,lng" string into { lat, lng } numbers.
 * Returns null if the string is missing or malformed.
 */
function parseCoord(str) {
  if (!str || !COORD_PATTERN.test(str.trim())) return null;
  const [lat, lng] = str.trim().split(',').map(Number);
  return { lat, lng };
}

/**
 * GET /api/routing/route
 * Query params:
 *   origin      — "latitude,longitude"  (required)
 *   destination — "latitude,longitude"  (required)
 *
 * Success 200: { distance, duration, polyline }
 * Error  400:  missing params or bad format
 * Error  502:  OSRM unreachable / error
 */
router.get('/route', requireAuth, async (req, res) => {
  const { origin, destination } = req.query;

  // 1. Validate presence
  if (!origin || !destination) {
    return res.status(400).json({ error: 'Both origin and destination coordinates are required.' });
  }

  // 2. Validate format
  const originCoord = parseCoord(origin);
  if (!originCoord) {
    return res.status(400).json({ error: 'Invalid coordinate format. Expected: latitude,longitude.' });
  }

  const destinationCoord = parseCoord(destination);
  if (!destinationCoord) {
    return res.status(400).json({ error: 'Invalid coordinate format. Expected: latitude,longitude.' });
  }

  // 3. Swap lat,lng → lng,lat for OSRM (OSRM uses longitude-first ordering)
  const osrmOrigin = `${originCoord.lng},${originCoord.lat}`;
  const osrmDestination = `${destinationCoord.lng},${destinationCoord.lat}`;

  // 4. Build OSRM request URL
  const osrmBaseUrl = process.env.OSRM_BASE_URL;
  const osrmUrl = `${osrmBaseUrl}/route/v1/driving/${osrmOrigin};${osrmDestination}?overview=full&geometries=polyline`;

  try {
    const response = await axios.get(osrmUrl);
    const data = response.data;

    // 5. Extract fields from OSRM response
    const route = data.routes && data.routes[0];
    if (!route) {
      return res.status(502).json({ error: 'Routing service unavailable. Please try again.' });
    }

    const distance = route.legs[0].distance;
    const duration = route.legs[0].duration;
    const polyline = route.geometry;

    return res.json({ distance, duration, polyline });
  } catch (err) {
    console.error('OSRM request failed:', err.message);
    return res.status(502).json({ error: 'Routing service unavailable. Please try again.' });
  }
});

module.exports = router;
