import { useGSAP } from '@gsap/react';
import gsap from 'gsap';
import { useEffect, useRef, useState, type ReactNode } from 'react';

gsap.registerPlugin(useGSAP);

export function prefersReducedMotion(): boolean {
  if (typeof window === 'undefined' || !window.matchMedia) return false;
  return window.matchMedia('(prefers-reduced-motion: reduce)').matches;
}

interface CollapsibleProps {
  open: boolean;
  children: ReactNode;
  className?: string;
}

/**
 * Smooth height + opacity + subtle Y slide collapsible wrapper powered by GSAP.
 * Restores `overflow: visible` after opening so dropdowns & focus rings never clip.
 */
export function Collapsible({ open, children, className = '' }: CollapsibleProps) {
  const outerRef = useRef<HTMLDivElement>(null);
  const innerRef = useRef<HTMLDivElement>(null);
  const [rendered, setRendered] = useState(open);
  const isFirstMount = useRef(true);

  useEffect(() => {
    if (open) setRendered(true);
  }, [open]);

  useGSAP(
    () => {
      const outer = outerRef.current;
      const inner = innerRef.current;
      if (!outer || !inner) return;

      if (isFirstMount.current) {
        isFirstMount.current = false;
        if (open) {
          gsap.set(outer, { height: 'auto', opacity: 1, overflow: 'visible' });
          gsap.set(inner, { y: 0 });
        } else {
          gsap.set(outer, { height: 0, opacity: 0, overflow: 'hidden' });
        }
        return;
      }

      if (prefersReducedMotion()) {
        if (open) {
          gsap.set(outer, { height: 'auto', opacity: 1, overflow: 'visible' });
          gsap.set(inner, { y: 0 });
        } else {
          gsap.set(outer, { height: 0, opacity: 0, overflow: 'hidden' });
          setRendered(false);
        }
        return;
      }

      gsap.killTweensOf([outer, inner]);

      if (open) {
        gsap.set(outer, { overflow: 'hidden' });
        const targetHeight = inner.offsetHeight;
        gsap.fromTo(
          outer,
          { height: outer.offsetHeight || 0, opacity: Number(gsap.getProperty(outer, 'opacity')) || 0 },
          {
            height: targetHeight,
            opacity: 1,
            duration: 0.3,
            ease: 'power2.out',
            onComplete: () => {
              gsap.set(outer, { height: 'auto', overflow: 'visible' });
            },
          },
        );
        gsap.fromTo(inner, { y: -6 }, { y: 0, duration: 0.3, ease: 'power2.out' });
      } else {
        gsap.set(outer, { overflow: 'hidden', height: outer.offsetHeight });
        gsap.to(outer, {
          height: 0,
          opacity: 0,
          duration: 0.22,
          ease: 'power2.inOut',
          onComplete: () => {
            setRendered(false);
          },
        });
        gsap.to(inner, { y: -4, duration: 0.2, ease: 'power2.in' });
      }
    },
    { dependencies: [open, rendered] },
  );

  if (!rendered && !open) return null;

  return (
    <div ref={outerRef} className={className} aria-hidden={!open}>
      <div ref={innerRef}>{children}</div>
    </div>
  );
}

interface CountUpProps {
  value: number;
  decimals?: number;
  suffix?: string;
  duration?: number;
  className?: string;
}

/**
 * GSAP-powered smooth numeric counter for match probabilities and NEWS2 scores.
 */
export function CountUp({
  value,
  decimals = 0,
  suffix = '',
  duration = 0.65,
  className = '',
}: CountUpProps) {
  const spanRef = useRef<HTMLSpanElement>(null);
  const currentRef = useRef({ val: 0 });
  const prevValueRef = useRef<number | null>(null);

  useGSAP(
    () => {
      const el = spanRef.current;
      if (!el) return;
      const start = prevValueRef.current ?? 0;
      prevValueRef.current = value;

      if (prefersReducedMotion()) {
        currentRef.current.val = value;
        el.textContent = `${value.toFixed(decimals)}${suffix}`;
        return;
      }

      currentRef.current.val = start;
      gsap.killTweensOf(currentRef.current);
      gsap.to(currentRef.current, {
        val: value,
        duration,
        ease: 'power3.out',
        onUpdate: () => {
          if (spanRef.current) {
            spanRef.current.textContent = `${currentRef.current.val.toFixed(decimals)}${suffix}`;
          }
        },
      });
    },
    { dependencies: [value, decimals, suffix, duration] },
  );

  return (
    <span ref={spanRef} className={`tabular-nums ${className}`}>
      {value.toFixed(decimals)}
      {suffix}
    </span>
  );
}

interface ModalShellProps {
  open: boolean;
  onClose: () => void;
  maxWidthClass?: string;
  className?: string;
  children: ReactNode;
}

/**
 * Unified GSAP backdrop-fade + spring-scale entrance wrapper for all modals.
 */
export function ModalShell({
  open,
  onClose,
  maxWidthClass = 'max-w-md',
  className = '',
  children,
}: ModalShellProps) {
  const rootRef = useRef<HTMLDivElement>(null);
  const backdropRef = useRef<HTMLDivElement>(null);
  const panelRef = useRef<HTMLDivElement>(null);

  useGSAP(
    () => {
      if (!open || !backdropRef.current || !panelRef.current) return;
      if (prefersReducedMotion()) {
        gsap.set(backdropRef.current, { opacity: 1 });
        gsap.set(panelRef.current, { opacity: 1, scale: 1, y: 0 });
        return;
      }
      gsap.fromTo(
        backdropRef.current,
        { opacity: 0 },
        { opacity: 1, duration: 0.22, ease: 'power2.out' },
      );
      gsap.fromTo(
        panelRef.current,
        { opacity: 0, scale: 0.94, y: 14 },
        { opacity: 1, scale: 1, y: 0, duration: 0.28, ease: 'power3.out' },
      );
    },
    { scope: rootRef, dependencies: [open] },
  );

  if (!open) return null;

  return (
    <div ref={rootRef} className="fixed inset-0 z-50 flex items-center justify-center p-4">
      <div
        ref={backdropRef}
        className="absolute inset-0 bg-black/55 backdrop-blur-[2px]"
        onClick={onClose}
      />
      <div
        ref={panelRef}
        className={`vital-card relative z-10 w-full shadow-2xl ${maxWidthClass} ${className}`}
      >
        {children}
      </div>
    </div>
  );
}
