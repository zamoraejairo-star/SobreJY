/* Utilidades compartidas: cliente Supabase, formato y seguridad */
(function () {
  const C = window.BODA_CONFIG || {};
  const configurado = C.SUPABASE_URL && !C.SUPABASE_URL.includes('TU-PROYECTO') && C.SUPABASE_ANON_KEY && C.SUPABASE_ANON_KEY !== 'TU_ANON_KEY';
  const sb = configurado && window.supabase ? window.supabase.createClient(C.SUPABASE_URL, C.SUPABASE_ANON_KEY) : null;

  const esc = (v) => String(v ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

  const MESES = ['enero','febrero','marzo','abril','mayo','junio','julio','agosto','septiembre','octubre','noviembre','diciembre'];
  const DIAS = ['domingo','lunes','martes','miércoles','jueves','viernes','sábado'];
  // fecha 'YYYY-MM-DD' sin conversión de zona horaria
  const partes = (f) => { const [y, m, d] = String(f).split('-').map(Number); return { y, m, d, dow: new Date(Date.UTC(y, m - 1, d)).getUTCDay() }; };
  const fechaLarga = (f) => { if (!f) return ''; const p = partes(f); return `${DIAS[p.dow]} ${p.d} de ${MESES[p.m - 1]} de ${p.y}`; };
  const fechaCorta = (f) => { if (!f) return ''; const p = partes(f); return `${p.d} de ${MESES[p.m - 1]} de ${p.y}`; };
  const hora12 = (h) => { if (!h) return ''; let [H, M] = h.split(':').map(Number); const s = H >= 12 ? 'p. m.' : 'a. m.'; H = H % 12 || 12; return `${H}:${String(M).padStart(2, '0')} ${s}`; };
  const fechaHora = (iso) => iso ? new Date(iso).toLocaleString('es-CO', { day: 'numeric', month: 'short', hour: 'numeric', minute: '2-digit' }) : '';

  // Desfase de una zona horaria para una fecha (p. ej. '-05:00')
  const desfase = (zona, fecha) => {
    try {
      const s = new Intl.DateTimeFormat('en-US', { timeZone: zona, timeZoneName: 'longOffset' }).formatToParts(new Date(fecha + 'T12:00:00Z')).find((p) => p.type === 'timeZoneName').value;
      const m = s.match(/GMT([+-]\d{2}):?(\d{2})?/); return m ? `${m[1]}:${m[2] || '00'}` : 'Z';
    } catch { return '-05:00'; }
  };
  const instanteEvento = (ev) => new Date(`${ev.fecha}T${(ev.hora || '15:00').slice(0, 5)}:00${desfase(ev.zona_horaria || 'America/Bogota', ev.fecha)}`);

  const urlFoto = (bucket, path) => (sb && path) ? sb.storage.from(bucket).getPublicUrl(path).data.publicUrl : '';
  const baseUrl = () => C.URL_PUBLICA ? C.URL_PUBLICA.replace(/\/?$/, '/') : new URL('./', location.href).href;
  const enlaceInvitacion = (token) => `${baseUrl()}?i=${encodeURIComponent(token)}`;
  const enlaceGaleria = (codigo) => `${baseUrl()}galeria.html?c=${encodeURIComponent(codigo)}`;

  const idAleatorio = (n = 16) => { const a = new Uint8Array(n); crypto.getRandomValues(a); return Array.from(a, (b) => 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789'[b % 62]).join(''); };

  // Reduce una imagen a JPEG (máx. lado) antes de subirla
  async function comprimir(file, max = 1920, q = 0.84) {
    const url = URL.createObjectURL(file);
    try {
      const img = await new Promise((ok, err) => { const i = new Image(); i.onload = () => ok(i); i.onerror = () => err(new Error('No se pudo leer la imagen')); i.src = url; });
      const k = Math.min(1, max / Math.max(img.naturalWidth, img.naturalHeight));
      const c = document.createElement('canvas'); c.width = Math.round(img.naturalWidth * k); c.height = Math.round(img.naturalHeight * k);
      c.getContext('2d').drawImage(img, 0, 0, c.width, c.height);
      return await new Promise((ok) => c.toBlob(ok, 'image/jpeg', q));
    } finally { URL.revokeObjectURL(url); }
  }

  const ERRORES = {
    CUPOS_EXCEDIDOS: 'El número de asistentes supera los cupos autorizados para esta invitación.',
    SIN_CUPOS_EVENTO: 'Lo sentimos, ya no quedan cupos suficientes en el evento. Escríbele a los novios.',
    PLAZO_VENCIDO: 'El plazo para responder ya terminó. Escríbele directamente a los novios.',
    EVENTO_PASADO: 'Esta celebración ya ocurrió.',
    INVITACION_NO_VALIDA: 'Este enlace de invitación no es válido.',
    MESA_LLENA: 'Esa mesa no tiene puestos suficientes para esta invitación.',
    GALERIA_CERRADA: 'La galería no está disponible en este momento.',
    ARCHIVO_NO_VALIDO: 'El archivo no es una imagen válida.',
    DEMASIADAS_FOTOS: 'Se están subiendo muchas fotos a la vez. Intenta de nuevo en un minuto.',
    FALTAN_EDADES: 'Indica si cada persona es adulto, niño o bebé.',
    tipos_validos: 'Revisa el tipo (adulto, niño o bebé) de cada asistente.',
    CANTIDAD_NO_VALIDA: 'La cantidad de cupos no es válida.',
    DEMASIADAS_SOLICITUDES: 'Ya enviaste varias solicitudes hoy. Escríbele directamente a los novios.',
    SOLICITUD_YA_RESUELTA: 'Esta solicitud ya fue respondida.',
    NO_AUTORIZADO: 'No tienes permiso para esta acción.',
    asistentes_validos: 'Los asistentes confirmados no pueden superar los cupos autorizados.',
    invitados_telefono_check: 'El teléfono no tiene un formato válido.',
    'Failed to fetch': 'Sin conexión. Revisa tu internet e intenta de nuevo.'
  };
  const mensajeError = (e) => {
    const t = (e && (e.message || e.error_description || e.msg)) || String(e);
    for (const k in ERRORES) if (t.includes(k)) return ERRORES[k];
    return t;
  };

  const libCargada = !!window.supabase;
  window.Boda = { sb, configurado, libCargada, esc, fechaLarga, fechaCorta, hora12, fechaHora, instanteEvento, urlFoto, baseUrl, enlaceInvitacion, enlaceGaleria, idAleatorio, comprimir, mensajeError, MESES };
})();
