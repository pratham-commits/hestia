(() => {
  const form = document.querySelector("[data-note]");
  const note = form ? form.querySelector("textarea[name=message]") : null;
  const send = form ? form.querySelector("[type=submit]") : null;
  const report = form ? form.querySelector("[data-report]") : null;
  const endpoint = form ? form.getAttribute("data-note") : "";
  if (!form || !note || !send || !endpoint) return;

  const idle = "Send";
  const issueUrl =
    /^https:\/\/github\.com\/pratham-commits\/hestia\/issues\/\d+$/;
  let opened = "";

  const setControl = (text, { busy = false } = {}) => {
    send.textContent = text;
    send.disabled = busy;
    send.setAttribute("aria-busy", busy ? "true" : "false");
  };

  const showReport = (url) => {
    if (!report) return;
    report.href = url;
    report.hidden = false;
  };

  const dropTab = (tab) => {
    if (tab && !tab.closed) tab.close();
  };

  const showIssue = (tab, url) => {
    showReport(url);
    if (url === opened) {
      dropTab(tab);
      return;
    }
    opened = url;
    if (!tab || tab.closed) return;
    tab.opener = null;
    tab.location.replace(url);
  };

  note.addEventListener("input", () => {
    if (!send.disabled && send.textContent !== idle) setControl(idle);
  });

  form.addEventListener("submit", async (event) => {
    event.preventDefault();
    const message = note.value.trim();
    if (message.length < 2) {
      setControl(idle);
      note.reportValidity();
      return;
    }
    const tab = report ? window.open("about:blank", "_blank") : null;
    setControl("Sending…", { busy: true });
    try {
      const res = await fetch(endpoint, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          message,
          website: form.website ? form.website.value : "",
        }),
      });
      const body = await res.json().catch(() => ({}));
      if (!res.ok) throw new Error("send");
      note.value = "";
      setControl(idle);
      const url =
        typeof body.url === "string" && issueUrl.test(body.url) ? body.url : "";
      if (url) showIssue(tab, url);
      else dropTab(tab);
    } catch {
      dropTab(tab);
      setControl("Could not send.");
    }
  });
})();
