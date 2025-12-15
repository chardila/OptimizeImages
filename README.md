# Image Optimizer Script

A powerful bash script to optimize JPG and PNG images by reducing file size while maintaining acceptable quality. The script automatically resizes images, adjusts quality, and ensures the final output is under 500KB.

## Features

- ✅ **Automatic Image Optimization**: Reduces image file size to under 500KB
- 🖼️ **Format Support**: Handles JPG, PNG, and HEIC images
- 🔄 **Format Conversion**: Automatically converts PNG and HEIC files to JPG for better compatibility and compression
- 📏 **Smart Resizing**: Resizes images to a maximum width of 1200px while maintaining aspect ratio
- 🎯 **Quality Control**: Iteratively adjusts quality (85% to 60%) to meet size requirements
- 🔒 **Safe Processing**: Creates automatic backups of original files
- 📊 **Detailed Reports**: Shows before/after file sizes and reduction percentage
- ⚡ **Intelligent Processing**: Skips optimization if file already meets requirements

## Prerequisites

Before using this script, you need to install the following dependencies:

### Ubuntu/Debian

```bash
sudo apt-get update
sudo apt-get install imagemagick jpegoptim
```

### macOS

```bash
brew install imagemagick jpegoptim
```

### Fedora/RHEL/CentOS

```bash
sudo dnf install ImageMagick jpegoptim
```

> [!NOTE]
> For HEIC support, ensure your ImageMagick installation includes the HEIC delegate (usually provided by `libheif`).
> You can verify this by running: `convert -list format | grep HEIC`

## Installation

1. Clone this repository:

```bash
git clone https://github.com/yourusername/OptimizeImages.git
cd OptimizeImages
```

2. Make the script executable:

```bash
chmod +x optimize-image.sh
```

## Usage

### Basic Usage

```bash
./optimize-image.sh /path/to/your/image.jpg
```

### Examples

**Optimize a JPG image:**
```bash
./optimize-image.sh photo.jpg
```

**Optimize a PNG image (will be converted to JPG):**
```bash
./optimize-image.sh screenshot.png
```

**Optimize a HEIC image (will be converted to JPG):**
```bash
./optimize-image.sh photo.heic
```

**Optimize with absolute path:**
```bash
./optimize-image.sh /home/user/Pictures/vacation.jpg
```

## How It Works

### For JPG Images

1. **Size Check**: If the image is already under 500KB, no processing is done
2. **Backup Creation**: Creates a `.backup` copy of the original file
3. **Resizing**: Reduces width to 1200px maximum (if larger), maintaining aspect ratio
4. **Quality Optimization**: Starts at 85% quality and uses `jpegoptim` to compress
5. **Iterative Reduction**: If still over 500KB, reduces quality in 5% increments down to 60%
6. **Metadata Stripping**: Removes EXIF and other metadata to reduce file size

### For PNG Images

1. **Size Check**: If the PNG is already under 500KB, no processing is done
2. **Backup Creation**: Creates a `.backup` copy of the original file
3. **Conversion**: Converts PNG to JPG format
4. **Optimization**: Applies the same JPG optimization process described above
5. **Replacement**: Replaces the original PNG file with the optimized JPG

### For HEIC Images

1. **Conversion**: Converts HEIC to JPG format
2. **Optimization**: Applies the same JPG optimization process described above
3. **Replacement**: Content is replaced by the new JPG file (original HEIC is deleted)

## Output

The script provides detailed feedback during processing:

```
Optimizing JPG image...
Creating backup of original file...
File still too large (1.2MiB). Reducing quality to 80...

✅ Optimization completed: photo.jpg
📊 Original size: 1.2MiB
📊 Optimized size: 487KiB
💾 Reduction: 745KiB (60%)
💼 Backup saved at: photo.jpg.backup
```

## Safety Features

- **Automatic Backups**: Original files are saved with a `.backup` extension
- **File Validation**: Checks MIME type to ensure the file is a valid image
- **Error Handling**: Restores backups if any error occurs during processing
- **Empty File Detection**: Prevents processing of corrupted or empty files

## Technical Details

- **Target Size**: 500KB (512,000 bytes)
- **Maximum Width**: 1200 pixels
- **Quality Range**: 85% to 60%
- **Quality Step**: 5% reduction per iteration
- **Supported Formats**: JPG, JPEG, PNG
- **Output Format**: JPG (PNG files are converted)

## Limitations

- If an image cannot be reduced to under 500KB even at 60% quality, a warning is displayed
- Very complex or high-resolution images may not reach the 500KB target
- The script modifies files in place (original is saved as `.backup`)

## Troubleshooting

### "ImageMagick (convert) is not installed"

Install ImageMagick using the package manager for your operating system (see Prerequisites).

### "jpegoptim is not installed"

Install jpegoptim using the package manager for your operating system (see Prerequisites).

### "The file is not a valid JPG or PNG image"

Ensure the file is actually an image and not corrupted. The script validates files using MIME type detection.

### "delegate failed" or HEIC errors

If processing HEIC files fails, your ImageMagick installation might lack HEIC support. You may need to install `libheif-examples` or `imagemagick-heic` depending on your distro, or compile ImageMagick with `--with-heic`.

### Permission Denied

Make sure the script is executable:
```bash
chmod +x optimize-image.sh
```

## License

This project is open source and available under the [MIT License](LICENSE).

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## Author

Created to simplify image optimization for web developers and content creators.

## Changelog

### Version 1.0.0
- Initial release
- JPG optimization with quality control
- PNG to JPG conversion
- Automatic backup creation
- Detailed progress reporting
