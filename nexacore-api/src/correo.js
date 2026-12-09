// Envío de correos (código de recuperación de contraseña).
// Con SMTP_HOST configurado se envía de verdad; si no, el código queda en el log del servidor
// para poder probar en desarrollo (en Render se ve en la pestaña Logs del servicio).
import nodemailer from 'nodemailer'

const smtp = process.env.SMTP_HOST
  ? nodemailer.createTransport({
    host: process.env.SMTP_HOST,
    port: Number(process.env.SMTP_PORT || 587),
    secure: Number(process.env.SMTP_PORT) === 465,
    auth: process.env.SMTP_USER ? { user: process.env.SMTP_USER, pass: process.env.SMTP_PASS } : undefined,
  })
  : null

export async function enviarCodigoRecuperacion(correo, codigo) {
  if (!smtp) {
    console.log(`[recuperación] Código para ${correo}: ${codigo} (configura SMTP_HOST para enviarlo por correo)`)
    return 'registro'
  }
  await smtp.sendMail({
    from: process.env.SMTP_FROM || process.env.SMTP_USER,
    to: correo,
    subject: 'NexaCore · Código para recuperar tu contraseña',
    text: `Tu código de verificación es ${codigo}. Vence en 30 minutos. Si no lo solicitaste, ignora este mensaje.`,
  })
  return 'correo'
}
