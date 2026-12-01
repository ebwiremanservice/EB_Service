/**
 * EB Records Routes
 * Defines all REST endpoints and attaches express-validator middleware.
 */

const express = require('express');
const { body } = require('express-validator');
const router = express.Router();
const authMiddleware = require('../middleware/authMiddleware');
const {
  checkEbNumber,
  createRecord,
  updateRecord,
  updateSchedule,
  getScheduledRecords,
  searchRecords,
  getLatestRecords,
  deleteRecord,
  getZones,
  getZonesSummary,
  renameZone,
  deleteZone,
} = require('../controllers/ebController');

// All EB Records routes require authenticated user session
router.use(authMiddleware);

// ─── Validation Rules ────────────────────────────────────────────────────────

const createRecordValidation = [
  body('ebNumber')
    .notEmpty().withMessage('EB Number is required.')
    .isLength({ min: 3, max: 30 }).withMessage('EB Number must be between 3 and 30 characters.'),

  body('ebNumbers')
    .optional()
    .isArray({ min: 1 }).withMessage('At least one EB Number is required.'),

  body('ebNumbers.*')
    .optional()
    .isString().trim()
    .isLength({ min: 3, max: 30 }).withMessage('Each EB Number must be between 3 and 30 characters.'),

  body('longitude')
    .notEmpty().withMessage('Longitude is required.')
    .isFloat({ min: -180, max: 180 }).withMessage('Longitude must be between -180 and 180.'),

  body('latitude')
    .notEmpty().withMessage('Latitude is required.')
    .isFloat({ min: -90, max: 90 }).withMessage('Latitude must be between -90 and 90.'),

  body('consumerName')
    .optional()
    .isLength({ max: 100 }).withMessage('Consumer name must be at most 100 characters.'),

  body('mobileNumber')
    .optional()
    .isLength({ max: 20 }).withMessage('Mobile number must be at most 20 characters.'),

  body('landmarkNotes')
    .optional()
    .isLength({ max: 300 }).withMessage('Landmark notes must be at most 300 characters.'),

  body('address')
    .optional()
    .isLength({ max: 500 }).withMessage('Address must be at most 500 characters.'),

  body('scheduledDate')
    .optional(),
];

const updateRecordValidation = [
  body('ebNumber')
    .optional()
    .isLength({ min: 3, max: 30 }).withMessage('EB Number must be between 3 and 30 characters.'),

  body('ebNumbers')
    .optional()
    .isArray({ min: 1 }).withMessage('At least one EB Number is required.'),

  body('ebNumbers.*')
    .optional()
    .isString().trim()
    .isLength({ min: 3, max: 30 }).withMessage('Each EB Number must be between 3 and 30 characters.'),

  body('consumerName')
    .optional()
    .isLength({ max: 100 }).withMessage('Consumer name must be at most 100 characters.'),

  body('mobileNumber')
    .optional()
    .isLength({ max: 20 }).withMessage('Mobile number must be at most 20 characters.'),

  body('landmarkNotes')
    .optional()
    .isLength({ max: 300 }).withMessage('Landmark notes must be at most 300 characters.'),

  body('address')
    .optional()
    .isLength({ max: 500 }).withMessage('Address must be at most 500 characters.'),

  body('scheduledDate')
    .optional(),
];

// ─── Routes ──────────────────────────────────────────────────────────────────

// GET  /api/eb-records/check-eb?ebNumber=07-123-004-567 (check if EB exists)
router.get('/check-eb', checkEbNumber);

// GET  /api/eb-records/scheduled?date=2026-11-02 (get scheduled house visits)
router.get('/scheduled', getScheduledRecords);

// GET  /api/eb-records/search?query=07-123
router.get('/search', searchRecords);

// GET  /api/eb-records/zones  — distinct zones registered by this user
router.get('/zones', getZones);

// GET  /api/eb-records/zones-summary  — zones with house counts
router.get('/zones-summary', getZonesSummary);

// PUT  /api/eb-records/zones/rename  — rename zone across all houses
router.put('/zones/rename', renameZone);

// DELETE /api/eb-records/zones  — delete zone (keep or delete houses)
router.delete('/zones', deleteZone);

// GET  /api/eb-records  — latest records (supports ?zone=)
router.get('/', getLatestRecords);

// POST /api/eb-records  — create unique record
router.post('/', createRecordValidation, createRecord);

// PUT / PATCH /api/eb-records/:id — update existing record
router.put('/:id', updateRecordValidation, updateRecord);
router.patch('/:id', updateRecordValidation, updateRecord);

// PATCH / PUT /api/eb-records/:id/schedule — schedule a visit
router.patch('/:id/schedule', updateSchedule);
router.put('/:id/schedule', updateSchedule);

// DELETE /api/eb-records/:id
router.delete('/:id', deleteRecord);

module.exports = router;
