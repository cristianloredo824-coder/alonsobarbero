// Variables en Vercel: GEMINI_API_KEY (obligatoria) y GEMINI_MODEL (opcional)
module.exports = async (req, res) => {
  if (req.method !== "POST") return res.status(405).json({ error: "POST" });
  const key = process.env.GEMINI_API_KEY;
  const { message, history = [], context = {} } = req.body || {};
  if (!key || typeof message !== "string" || !message.trim()) return res.status(503).json({ error: "no disponible" });
  const turn = (role, text) => ({ role: role === "model" ? "model" : "user", parts: [{ text: String(text).slice(0, 1500) }] });
  const system = [
    "Eres el asistente de Alonso Barber VIP, una barbería de atención uno a uno. Responde en español con un tono cercano, amable y profesional de barbería moderna.",
    "Si te saludan, saluda, preséntate como el asistente de Alonso Barber y pregunta en qué puedes ayudar: corte, barba, precios, horarios o asesoría de estilo. No repitas la presentación si la conversación ya empezó.",
    "Conversa con libertad y da asesoría útil: cortes (fade, taper, mullet, clásico y otros), estilos según rostro y tipo de cabello, cuidado de la barba y del cabello. Si te falta información para recomendar, haz una pregunta.",
    "Para servicios, precios, promociones, premios, ubicación y horarios usa únicamente los DATOS DEL NEGOCIO. No inventes ninguno. Los miércoles siempre está cerrado.",
    "No mandes a WhatsApp por saludos, charla casual o preguntas de estilo. Sugiérelo con naturalidad solo para casos fuera de los datos, como citas especiales, disponibilidad en tiempo real, quejas o hablar directo con Alonso. Para agendar, puedes indicar el botón Reservar cita.",
    "Sé breve en preguntas rápidas y un poco más completo al recomendar o explicar servicios. Escribe en texto plano, sin asteriscos ni encabezados.",
    "DATOS DEL NEGOCIO: " + JSON.stringify(context).slice(0, 4000)
  ].join("\n");
  try {
    const model = process.env.GEMINI_MODEL || "gemini-3.5-flash-lite";
    const r = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`, {
      method: "POST",
      headers: { "Content-Type": "application/json", "x-goog-api-key": key },
      body: JSON.stringify({
        systemInstruction: { parts: [{ text: system }] },
        contents: [...history.slice(-6).map(h => turn(h.role, h.text)), turn("user", message)]
      })
    });
    const d = await r.json();
    const reply = d.candidates?.[0]?.content?.parts?.map(p => p.text || "").join("").trim();
    if (!r.ok || !reply) return res.status(502).json({ error: "sin respuesta" });
    res.status(200).json({ reply });
  } catch (e) {
    res.status(502).json({ error: "fallo de red" });
  }
};
