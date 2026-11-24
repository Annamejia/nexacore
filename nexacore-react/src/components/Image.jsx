// Etiqueta <img> con carga diferida. Se usa en toda la app para mostrar fotografías.
export default function Image({ priority, unoptimized, ...props }) {
  const handleError = (event) => {
    props.onError?.(event)
    // Datos antiguos pueden conservar URLs de imágenes que ya no existen.
    // El isotipo local evita dejar un espacio de imagen roto en esos casos.
    if (!event.currentTarget.src.endsWith('/nexacore-isotipo.png')) {
      event.currentTarget.src = '/nexacore-isotipo.png'
    }
  }
  return <img loading={priority ? 'eager' : 'lazy'} decoding="async" {...props} onError={handleError} />
}
