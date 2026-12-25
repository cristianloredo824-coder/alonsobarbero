// Entrega al navegador la URL y la llave pública (anon) desde las variables de Vercel
module.exports = (req, res) => {
  const url = (process.env.SUPABASE_URL || "").trim();
  let anonKey = (process.env.SUPABASE_ANON_KEY || "").trim();
  // Nunca publicar una llave secreta por error
  try {
    const rol = JSON.parse(Buffer.from(anonKey.split(".")[1], "base64url").toString()).role;
    if (rol === "service_role") anonKey = "";
  } catch (e) {}
  if (anonKey.startsWith("sb_secret_")) anonKey = "";
  res.setHeader("Content-Type", "application/javascript; charset=utf-8");
  res.setHeader("Cache-Control", "no-store");
  res.status(200).send("window.ABV_ENV=" + JSON.stringify({ url, anonKey }) + ";");
};
