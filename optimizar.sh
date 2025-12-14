#!/bin/bash

# Verificar si ImageMagick y jpegoptim están instalados
command -v convert >/dev/null 2>&1 || { echo "Error: ImageMagick (convert) no está instalado"; exit 1; }
command -v jpegoptim >/dev/null 2>&1 || { echo "Error: jpegoptim no está instalado"; exit 1; }

# Verificar si se proporcionó un archivo de entrada
if [ -z "$1" ]; then
    echo "Por favor, proporciona el archivo de imagen a optimizar."
    exit 1
fi

# Verificar si el archivo existe
if [ ! -f "$1" ]; then
    echo "El archivo $1 no existe."
    exit 1
fi

# Obtener extensión del archivo
file="$1"
ext="${file##*.}"

# Validar que sea realmente una imagen usando MIME type
mime_type=$(file -b --mime-type "$file" 2>/dev/null)
if [[ ! "$mime_type" =~ ^image/(jpeg|png)$ ]]; then
    echo "Error: El archivo no es una imagen JPG o PNG válida (tipo detectado: $mime_type)"
    exit 1
fi

# Obtener tamaño del archivo original
size_before=$(stat -c%s "$file" 2>/dev/null || stat -f%z "$file" 2>/dev/null)

# Validar que el archivo no esté vacío
if [ "$size_before" -eq 0 ]; then
    echo "Error: El archivo está vacío"
    exit 1
fi

# Flag para indicar si se procesó el archivo
file_processed=false

# Función para optimizar imágenes JPG
optimize_jpg() {
    echo "Optimizando imagen JPG..."
    local max_size=512000  # 500KB en bytes
    local quality=85
    local min_quality=60
    
    # Verificar tamaño del archivo original
    local original_size=$(stat -c%s "$file" 2>/dev/null || stat -f%z "$file" 2>/dev/null)
    
    # Si el archivo ya es menor a 500KB, no hacer nada
    if [ $original_size -lt $max_size ]; then
        echo "✅ El archivo ya es menor a 500KB ($(numfmt --to=iec-i --suffix=B $original_size 2>/dev/null || echo "$original_size bytes")). No se requiere optimización."
        return 0
    fi
    
    # Crear backup del archivo original
    echo "Creando backup del archivo original..."
    cp "$file" "${file}.backup" || {
        echo "Error al crear backup del archivo"
        exit 1
    }
    
    # Marcar que el archivo será procesado
    file_processed=true
    
    # Redimensionar solo si es mayor a 1200px de ancho (el '>' evita aumentar imágenes pequeñas)
    convert "$file" -resize '1200x>' -quality $quality -strip "$file" || {
        echo "Error al redimensionar la imagen"
        # Restaurar backup
        mv "${file}.backup" "$file"
        exit 1
    }

    # Optimizar JPG con jpegoptim (silenciar errores no críticos)
    jpegoptim --max=500k "$file" 2>/dev/null
    
    # Verificar si el archivo sigue siendo mayor a 500KB
    current_size=$(stat -c%s "$file" 2>/dev/null || stat -f%z "$file" 2>/dev/null)
    
    # Si jpegoptim no logró reducir a 500KB, reducir calidad iterativamente
    while [ $current_size -gt $max_size ] && [ $quality -ge $min_quality ]; do
        quality=$((quality - 5))
        echo "Archivo aún muy grande ($(numfmt --to=iec-i --suffix=B $current_size 2>/dev/null || echo "$current_size bytes")). Reduciendo calidad a $quality..."
        convert "${file}.backup" -resize '1200x>' -quality $quality -strip "$file" || {
            echo "Error al reducir calidad"
            mv "${file}.backup" "$file"
            exit 1
        }
        jpegoptim --max=500k "$file" 2>/dev/null
        current_size=$(stat -c%s "$file" 2>/dev/null || stat -f%z "$file" 2>/dev/null)
    done
    
    if [ $current_size -gt $max_size ]; then
        echo "⚠️  Advertencia: No se pudo reducir el archivo a menos de 500KB con calidad mínima $min_quality"
    fi
}

# Función para convertir imágenes PNG a JPG
optimize_png() {
    echo "Convirtiendo PNG a JPG..."
    local max_size=512000  # 500KB en bytes
    local quality=85
    local min_quality=60
    local new_file="${file%.*}.jpg"
    
    # Verificar tamaño del archivo original
    local original_size=$(stat -c%s "$file" 2>/dev/null || stat -f%z "$file" 2>/dev/null)
    
    # Si el archivo ya es menor a 500KB, no hacer nada
    if [ $original_size -lt $max_size ]; then
        echo "✅ El archivo PNG ya es menor a 500KB ($(numfmt --to=iec-i --suffix=B $original_size 2>/dev/null || echo "$original_size bytes")). No se requiere conversión."
        return 0
    fi
    
    # Crear backup del archivo original
    echo "Creando backup del archivo original..."
    cp "$file" "${file}.backup" || {
        echo "Error al crear backup del archivo"
        exit 1
    }
    
    # Marcar que el archivo será procesado
    file_processed=true
    
    # Convertir PNG a JPG (solo redimensiona si es mayor a 1200px)
    convert "$file" -resize '1200x>' -quality $quality -strip "$new_file" || {
        echo "Error al convertir PNG a JPG"
        mv "${file}.backup" "$file"
        exit 1
    }
    
    # Optimizar JPG
    jpegoptim --max=500k "$new_file" 2>/dev/null
    current_size=$(stat -c%s "$new_file" 2>/dev/null || stat -f%z "$new_file" 2>/dev/null)
    
    # Reducir calidad iterativamente si es necesario
    while [ $current_size -gt $max_size ] && [ $quality -ge $min_quality ]; do
        quality=$((quality - 5))
        echo "Reduciendo calidad JPG a $quality..."
        convert "${file}.backup" -resize '1200x>' -quality $quality -strip "$new_file" || {
            echo "Error al reducir calidad"
            rm -f "$new_file"
            mv "${file}.backup" "$file"
            exit 1
        }
        jpegoptim --max=500k "$new_file" 2>/dev/null
        current_size=$(stat -c%s "$new_file" 2>/dev/null || stat -f%z "$new_file" 2>/dev/null)
    done
    
    # Reemplazar PNG con JPG
    rm -f "$file"
    mv "$new_file" "$file"
    echo "✅ Convertido de PNG a JPG: $file"
    
    if [ $current_size -gt $max_size ]; then
        echo "⚠️  Advertencia: No se pudo reducir el archivo a menos de 500KB"
    fi
}

# Convertir extensión a minúsculas para comparación case-insensitive
ext_lower=$(echo "$ext" | tr '[:upper:]' '[:lower:]')

# Verificar el tipo de archivo y ejecutar la optimización correspondiente
if [[ "$ext_lower" == "jpg" || "$ext_lower" == "jpeg" ]]; then
    optimize_jpg
elif [[ "$ext_lower" == "png" ]]; then
    optimize_png
else
    echo "Formato de archivo no soportado. Solo se admiten imágenes JPG y PNG."
    # Eliminar backup si no se procesó
    rm -f "${file}.backup"
    exit 1
fi

# Mostrar resumen solo si el archivo fue procesado
if [ "$file_processed" = true ]; then
    # Obtener tamaño del archivo optimizado
    size_after=$(stat -c%s "$file" 2>/dev/null || stat -f%z "$file" 2>/dev/null)
    
    # Calcular reducción de tamaño
    reduction=$((size_before - size_after))
    
    # Calcular porcentaje (evitar división por cero)
    if [ $size_before -gt 0 ]; then
        percentage=$((reduction * 100 / size_before))
    else
        percentage=0
    fi
    
    echo ""
    echo "✅ Optimización completada: $file"
    echo "📊 Tamaño original: $(numfmt --to=iec-i --suffix=B $size_before 2>/dev/null || echo "$size_before bytes")"
    echo "📊 Tamaño optimizado: $(numfmt --to=iec-i --suffix=B $size_after 2>/dev/null || echo "$size_after bytes")"
    echo "💾 Reducción: $(numfmt --to=iec-i --suffix=B $reduction 2>/dev/null || echo "$reduction bytes") ($percentage%)"
    echo "💼 Backup guardado en: ${file}.backup"
else
    echo ""
    echo "✅ Proceso completado: $file"
    echo "ℹ️  No se realizaron cambios (el archivo ya cumple los requisitos)"
fi
