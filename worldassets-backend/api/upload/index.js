const Busboy = require("busboy");
const { verifyAuth } = require("../../middleware/auth.middleware");
const { uploadStream, listResources, listResourcesByTag } = require("../../services/cloudinary.service");
const { handleSecurityAndCors } = require("../../middleware/security-headers");
const { handleError, AppError } = require("../../middleware/error-handler");

module.exports = async function handler(req, res) {
  const isPreflight = handleSecurityAndCors(req, res);
  if (isPreflight) return;

  try {
    // 1. Verify caller authentication
    await verifyAuth(req);

    const validFolders = ["profile_photos", "organization_logos", "asset_images", "asset_attachments"];
    const validTags = ["receipts", "warranties", "manuals"];

    // ────────────────────────────────────────────────────────────────────────
    // GET: List folder resources or tagged resources
    // ────────────────────────────────────────────────────────────────────────
    if (req.method === "GET") {
      const { folder, tag } = req.query;
      
      let files = [];
      if (tag) {
        if (!validTags.includes(tag)) {
          throw new AppError(400, "Invalid tag parameter.", "INVALID_TAG");
        }
        files = await listResourcesByTag(tag);
      } else {
        if (!folder || !validFolders.includes(folder)) {
          throw new AppError(400, "Valid folder query parameter is required.", "INVALID_FOLDER");
        }
        files = await listResources(folder);
      }

      res.statusCode = 200;
      res.setHeader("Content-Type", "application/json");
      res.end(JSON.stringify(files));
      return;
    }

    // ────────────────────────────────────────────────────────────────────────
    // POST: Stream file to Cloudinary
    // ────────────────────────────────────────────────────────────────────────
    if (req.method === "POST") {
      const { folder, tag } = req.query;
      if (!folder || !validFolders.includes(folder)) {
        throw new AppError(400, "Valid folder query parameter is required.", "INVALID_FOLDER");
      }

      if (tag && !validTags.includes(tag)) {
        throw new AppError(400, "Invalid tag parameter.", "INVALID_TAG");
      }

      // Max sizes: 2MB for profile/logos, 10MB for operational assets/files
      const isLargeLimit = folder === "asset_images" || folder === "asset_attachments";
      const maxLimit = isLargeLimit ? 10 * 1024 * 1024 : 2 * 1024 * 1024;

      const busboy = Busboy({
        headers: req.headers,
        limits: { files: 1, fileSize: maxLimit }
      });

      let fileUploadedPromise = null;
      let validationError = null;

      await new Promise((resolve, reject) => {
        busboy.on("file", (fieldname, fileStream, info) => {
          const { filename, mimeType } = info;

          const isImage = mimeType.startsWith("image/");
          const isDoc = [
            "application/pdf",
            "application/msword",
            "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
            "application/vnd.ms-excel",
            "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
            "text/plain"
          ].includes(mimeType);

          if (!isImage && !isDoc) {
            fileStream.resume(); // Discard unread stream buffer
            validationError = new AppError(400, `Unsupported file MIME type: ${mimeType}`, "UNSUPPORTED_MIME");
            return;
          }

          // Pipe directly to Cloudinary upload stream
          fileUploadedPromise = uploadStream(fileStream, folder, mimeType, tag);
        });

        busboy.on("finish", () => {
          resolve();
        });

        busboy.on("error", (err) => {
          reject(new AppError(500, err.message, "UPLOAD_PARSING_ERROR"));
        });

        req.pipe(busboy);
      });

      if (validationError) {
        throw validationError;
      }

      if (!fileUploadedPromise) {
        throw new AppError(400, "No file payload was transmitted.", "EMPTY_UPLOAD");
      }

      const uploadResult = await fileUploadedPromise;
      
      res.statusCode = 200;
      res.setHeader("Content-Type", "application/json");
      res.end(JSON.stringify({
        success: true,
        url: uploadResult.secure_url,
        public_id: uploadResult.public_id
      }));
      return;
    }

    res.statusCode = 405;
    res.setHeader("Content-Type", "application/json");
    res.end(JSON.stringify({ error: { code: "METHOD_NOT_ALLOWED", message: "Method not allowed." } }));
  } catch (error) {
    handleError(error, req, res);
  }
};

// Disable Vercel body-parser so Busboy can consume the raw stream directly
module.exports.config = {
  api: {
    bodyParser: false
  }
};
