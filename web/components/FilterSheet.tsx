"use client";

import { useId, useRef, useState } from "react";
import { fold } from "@/lib/search";
import { useLang } from "./prefs";

export type Option = { value: string; label: string; hint?: string; image?: string };

/**
 * Remplace la liste déroulante du navigateur : un panneau qui monte du bas sur
 * téléphone (fenêtre centrée sur grand écran), avec images et recherche.
 */
export function FilterSheet({ title, options, value, onChange, search }: {
  title: string;
  options: Option[];
  value: string;
  onChange: (value: string) => void;
  /** Affiche un champ de recherche : utile pour les longues listes. */
  search?: string;
}) {
  const en = useLang() === "en";
  const dialog = useRef<HTMLDialogElement>(null);
  const heading = useId();
  const [q, setQ] = useState("");
  const current = options.find((o) => o.value === value) ?? options[0];
  const shown = options.filter((o) => fold(o.label).includes(fold(q)));

  return (
    <>
      <button type="button" className="pick" aria-haspopup="dialog" onClick={() => { setQ(""); dialog.current?.showModal(); }}>
        <span>
          <small>{title}</small>
          <b>{current.label}</b>
        </span>
        <i aria-hidden="true">▾</i>
      </button>

      {/* Un appui sur le fond assombri ferme le panneau. */}
      <dialog ref={dialog} className="sheet" aria-labelledby={heading} onClick={(e) => e.target === dialog.current && dialog.current?.close()}>
        <div className="head">
          <h2 id={heading}>{title}</h2>
          <button type="button" onClick={() => dialog.current?.close()} aria-label={en ? "Close" : "Fermer"}>✕</button>
        </div>
        {search && <input type="search" value={q} onChange={(e) => setQ(e.target.value)} placeholder={search} aria-label={search} />}
        <ul>
          {shown.map((o) => (
            <li key={o.value}>
              <button type="button" aria-pressed={o.value === current.value} onClick={() => { onChange(o.value); dialog.current?.close(); }}>
                {o.image !== undefined && (o.image ? <img src={o.image} alt="" loading="lazy" /> : <span className="dot" />)}
                <span>
                  {o.label}
                  {o.hint && <small>{o.hint}</small>}
                </span>
              </button>
            </li>
          ))}
          {!shown.length && <li className="none">{en ? "Nothing found." : "Aucun résultat."}</li>}
        </ul>
      </dialog>
    </>
  );
}
