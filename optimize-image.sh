#!/bin/bash

# Check if ImageMagick and jpegoptim are installed
command -v convert >/dev/null 2>&1 || { echo "Error: ImageMagick (convert) is not installed"; exit 1; }
command -v jpegoptim >/dev/null 2>&1 || { echo "Error: jpegoptim is not installed"; exit 1; }

# Check if an input file was provided
if [ -z "$1" ]; then
    echo "Please provide the image file to optimize."
    exit 1
fi

# Check if the file exists
if [ ! -f "$1" ]; then
    echo "The file $1 does not exist."
    exit 1
fi

# Get file extension
file="$1"
ext="${file##*.}"

# Validate that it's actually an image using MIME type
mime_type=$(file -b --mime-type "$file" 2>/dev/null)
if [[ ! "$mime_type" =~ ^image/(jpeg|png|heic|heif)$ ]]; then
    echo "Error: The file is not a valid JPG, PNG, or HEIC image (detected type: $mime_type)"
    exit 1
fi

# Get original file size
size_before=$(stat -c%s "$file" 2>/dev/null || stat -f%z "$file" 2>/dev/null)

# Validate that the file is not empty
if [ "$size_before" -eq 0 ]; then
    echo "Error: The file is empty"
    exit 1
fi

# Flag to indicate if the file was processed
file_processed=false

# Function to optimize JPG images
optimize_jpg() {
    echo "Optimizing JPG image..."
    local max_size=512000  # 500KB in bytes
    local quality=85
    local min_quality=60
    
    # Check original file size
    local original_size=$(stat -c%s "$file" 2>/dev/null || stat -f%z "$file" 2>/dev/null)
    
    # If the file is already less than 500KB, do nothing
    if [ $original_size -lt $max_size ]; then
        echo "✅ The file is already less than 500KB ($(numfmt --to=iec-i --suffix=B $original_size 2>/dev/null || echo "$original_size bytes")). No optimization required."
        return 0
    fi
    
    # Create backup of original file
    echo "Creating backup of original file..."
    cp "$file" "${file}.backup" || {
        echo "Error creating file backup"
        exit 1
    }
    
    # Mark that the file will be processed
    file_processed=true
    
    # Resize only if width is greater than 1200px (the '>' prevents upscaling small images)
    convert "$file" -resize '1200x>' -quality $quality -strip "$file" || {
        echo "Error resizing the image"
        # Restore backup
        mv "${file}.backup" "$file"
        exit 1
    }

    # Optimize JPG with jpegoptim (silence non-critical errors)
    jpegoptim --max=500k "$file" 2>/dev/null
    
    # Check if the file is still larger than 500KB
    current_size=$(stat -c%s "$file" 2>/dev/null || stat -f%z "$file" 2>/dev/null)
    
    # If jpegoptim didn't reduce to 500KB, reduce quality iteratively
    while [ $current_size -gt $max_size ] && [ $quality -ge $min_quality ]; do
        quality=$((quality - 5))
        echo "File still too large ($(numfmt --to=iec-i --suffix=B $current_size 2>/dev/null || echo "$current_size bytes")). Reducing quality to $quality..."
        convert "${file}.backup" -resize '1200x>' -quality $quality -strip "$file" || {
            echo "Error reducing quality"
            mv "${file}.backup" "$file"
            exit 1
        }
        jpegoptim --max=500k "$file" 2>/dev/null
        current_size=$(stat -c%s "$file" 2>/dev/null || stat -f%z "$file" 2>/dev/null)
    done
    
    if [ $current_size -gt $max_size ]; then
        echo "⚠️  Warning: Could not reduce the file to less than 500KB with minimum quality $min_quality"
    fi
}

# Function to convert PNG images to JPG
optimize_png() {
    echo "Converting PNG to JPG..."
    local max_size=512000  # 500KB in bytes
    local quality=85
    local min_quality=60
    local new_file="${file%.*}.jpg"
    
    # Check original file size
    local original_size=$(stat -c%s "$file" 2>/dev/null || stat -f%z "$file" 2>/dev/null)
    
    # If the file is already less than 500KB, do nothing
    if [ $original_size -lt $max_size ]; then
        echo "✅ The PNG file is already less than 500KB ($(numfmt --to=iec-i --suffix=B $original_size 2>/dev/null || echo "$original_size bytes")). No conversion required."
        return 0
    fi
    
    # Create backup of original file
    echo "Creating backup of original file..."
    cp "$file" "${file}.backup" || {
        echo "Error creating file backup"
        exit 1
    }
    
    # Mark that the file will be processed
    file_processed=true
    
    # Convert PNG to JPG (only resize if larger than 1200px)
    convert "$file" -resize '1200x>' -quality $quality -strip "$new_file" || {
        echo "Error converting PNG to JPG"
        mv "${file}.backup" "$file"
        exit 1
    }
    
    # Optimize JPG
    jpegoptim --max=500k "$new_file" 2>/dev/null
    current_size=$(stat -c%s "$new_file" 2>/dev/null || stat -f%z "$new_file" 2>/dev/null)
    
    # Reduce quality iteratively if necessary
    while [ $current_size -gt $max_size ] && [ $quality -ge $min_quality ]; do
        quality=$((quality - 5))
        echo "Reducing JPG quality to $quality..."
        convert "${file}.backup" -resize '1200x>' -quality $quality -strip "$new_file" || {
            echo "Error reducing quality"
            rm -f "$new_file"
            mv "${file}.backup" "$file"
            exit 1
        }
        jpegoptim --max=500k "$new_file" 2>/dev/null
        current_size=$(stat -c%s "$new_file" 2>/dev/null || stat -f%z "$new_file" 2>/dev/null)
    done
    
    # Replace PNG with JPG
    rm -f "$file"
    mv "$new_file" "$file"
    echo "✅ Converted from PNG to JPG: $file"
    

    if [ $current_size -gt $max_size ]; then
        echo "⚠️  Warning: Could not reduce the file to less than 500KB"
    fi
}

# Function to convert HEIC images to JPG
optimize_heic() {
    echo "Converting HEIC to JPG..."
    local max_size=512000  # 500KB in bytes
    local quality=85
    local min_quality=60
    local new_file="${file%.*}.jpg"
    
    # Create backup of original file
    echo "Creating backup of original file..."
    cp "$file" "${file}.backup" || {
        echo "Error creating file backup"
        exit 1
    }
    
    # Mark that the file will be processed
    file_processed=true
    
    # Convert HEIC to JPG
    convert "$file" -resize '1200x>' -quality $quality -strip "$new_file" || {
        echo "Error converting HEIC to JPG"
        mv "${file}.backup" "$file"
        exit 1
    }
    
    # Optimize JPG
    jpegoptim --max=500k "$new_file" 2>/dev/null
    current_size=$(stat -c%s "$new_file" 2>/dev/null || stat -f%z "$new_file" 2>/dev/null)
    
    # Reduce quality iteratively if necessary
    while [ $current_size -gt $max_size ] && [ $quality -ge $min_quality ]; do
        quality=$((quality - 5))
        echo "Reducing JPG quality to $quality..."
        convert "${file}.backup" -resize '1200x>' -quality $quality -strip "$new_file" || {
            echo "Error reducing quality"
            rm -f "$new_file"
            mv "${file}.backup" "$file"
            exit 1
        }
        jpegoptim --max=500k "$new_file" 2>/dev/null
        current_size=$(stat -c%s "$new_file" 2>/dev/null || stat -f%z "$new_file" 2>/dev/null)
    done
    
    # Remove original HEIC file and keep the new JPG
    # We do NOT rename new_file back to file because we want the .jpg extension
    rm -f "$file"
    file="$new_file" # Update the file variable to point to the new JPG
    echo "✅ Converted from HEIC to JPG: $file"
    
    if [ $current_size -gt $max_size ]; then
        echo "⚠️  Warning: Could not reduce the file to less than 500KB"
    fi
}

# Convert extension to lowercase for case-insensitive comparison
ext_lower=$(echo "$ext" | tr '[:upper:]' '[:lower:]')

# Check file type and execute corresponding optimization
if [[ "$ext_lower" == "jpg" || "$ext_lower" == "jpeg" ]]; then
    optimize_jpg
elif [[ "$ext_lower" == "png" ]]; then
    optimize_png
elif [[ "$ext_lower" == "heic" || "$ext_lower" == "heif" ]]; then
    optimize_heic
else
    echo "Unsupported file format. Only JPG, PNG, and HEIC images are supported."
    # Remove backup if not processed
    rm -f "${file}.backup"
    exit 1
fi

# Show summary only if the file was processed
if [ "$file_processed" = true ]; then
    # Get optimized file size
    size_after=$(stat -c%s "$file" 2>/dev/null || stat -f%z "$file" 2>/dev/null)
    
    # Calculate size reduction
    reduction=$((size_before - size_after))
    
    # Calculate percentage (avoid division by zero)
    if [ $size_before -gt 0 ]; then
        percentage=$((reduction * 100 / size_before))
    else
        percentage=0
    fi
    
    echo ""
    echo "✅ Optimization completed: $file"
    echo "📊 Original size: $(numfmt --to=iec-i --suffix=B $size_before 2>/dev/null || echo "$size_before bytes")"
    echo "📊 Optimized size: $(numfmt --to=iec-i --suffix=B $size_after 2>/dev/null || echo "$size_after bytes")"
    echo "💾 Reduction: $(numfmt --to=iec-i --suffix=B $reduction 2>/dev/null || echo "$reduction bytes") ($percentage%)"
    echo "💼 Backup saved at: ${file}.backup"
else
    echo ""
    echo "✅ Process completed: $file"
    echo "ℹ️  No changes were made (the file already meets the requirements)"
fi
