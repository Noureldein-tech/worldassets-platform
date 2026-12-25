const cloudinary = require("cloudinary").v2;
const env = require("../config/env");
const crypto = require("crypto");

cloudinary.config({
  cloud_name: env.CLOUDINARY_CLOUD_NAME,
  api_key: env.CLOUDINARY_API_KEY,
  api_secret: env.CLOUDINARY_API_SECRET
});

/**
 * Streams upload directly to Cloudinary without memory buffering.
 * @param {Readable} fileStream - The node stream of the file
 * @param {string} folder - Destination folder on Cloudinary
 * @param {string} mimeType - The file MIME type
 * @param {string} [tag] - Optional search tag
 */
function uploadStream(fileStream, folder, mimeType, tag) {
  return new Promise((resolve, reject) => {
    // Generate UUID public ID (never leak email, Firebase uid, or organization ids)
    const publicId = crypto.randomUUID();
    
    const uploadOptions = {
      folder: folder,
      public_id: publicId,
      overwrite: false,
      invalidate: true,
      resource_type: "auto"
    };

    if (tag) {
      uploadOptions.tags = [tag];
    }

    // Auto-compression & format conversion optimization for image types
    if (mimeType.startsWith("image/")) {
      uploadOptions.quality = "auto";
      uploadOptions.fetch_format = "auto";
    }

    const stream = cloudinary.uploader.upload_stream(uploadOptions, (error, result) => {
      if (error) {
        return reject(error);
      }
      resolve(result);
    });

    fileStream.pipe(stream);
  });
}

/**
 * Lists resources located inside a specific folder prefix.
 * @param {string} folder - The folder to list files from
 */
async function listResources(folder) {
  try {
    const result = await cloudinary.api.resources({
      type: "upload",
      prefix: folder,
      max_results: 100
    });
    return result.resources.map(resource => resource.secure_url);
  } catch (error) {
    console.error("❌ Failed to list resources from Cloudinary:", error);
    throw error;
  }
}

/**
 * Lists resources by tag.
 * @param {string} tag - The tag to list files by
 */
async function listResourcesByTag(tag) {
  try {
    const result = await cloudinary.api.resources_by_tag(tag, {
      max_results: 100
    });
    return result.resources.map(resource => resource.secure_url);
  } catch (error) {
    console.error("❌ Failed to list resources by tag from Cloudinary:", error);
    throw error;
  }
}

module.exports = { uploadStream, listResources, listResourcesByTag };
