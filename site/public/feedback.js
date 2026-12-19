(() => {
  const toggle = document.querySelector("[data-feedback-toggle]");
  const form = document.querySelector("[data-feedback]");
  const status = document.querySelector("[data-feedback-status]");
  const note = document.querySelector("#feedback-note");
  if (!toggle || !form || !status || !note) return;

  const setStatus = (text) => {
    status.textContent = text;
  };

  toggle.addEventListener("click", () => {
    const open = form.hasAttribute("hidden");
    if (open) {
      form.removeAttribute("hidden");
      toggle.setAttribute("aria-expanded", "true");
      setStatus("");
      note.focus();
    } else {
      form.setAttribute("hidden", "");
      toggle.setAttribute("aria-expanded", "false");
    }
  });

  form.addEventListener("submit", async (event) => {
    event.preventDefault();
    const message = note.value.trim();
    if (message.length < 2) {
      setStatus("Write a short note.");
      return;
    }
    const send = form.querySelector("[type=submit]");
    if (send) send.disabled = true;
    setStatus("Sending…");
    try {
      const res = await fetch("/api/feedback", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          message,
          website: form.website ? form.website.value : "",
        }),
      });
      if (!res.ok) throw new Error("send");
      note.value = "";
      setStatus("Sent.");
    } catch {
      setStatus("Could not send.");
    } finally {
      if (send) send.disabled = false;
    }
  });
})();
