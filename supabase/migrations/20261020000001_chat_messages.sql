-- ATANI Chat System Enhancements
-- Creates chat_messages table and enables Supabase Realtime publication

CREATE TABLE IF NOT EXISTS public.chat_messages (
    id TEXT PRIMARY KEY,
    sender_id TEXT NOT NULL,
    sender_name TEXT NOT NULL,
    recipient_name TEXT NOT NULL,
    text TEXT NOT NULL,
    product_attachment JSONB,
    order_id_attachment TEXT,
    is_from_buyer BOOLEAN DEFAULT true,
    is_read BOOLEAN DEFAULT false,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Enable RLS
ALTER TABLE public.chat_messages ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Allow public read chat messages" ON public.chat_messages
    FOR SELECT USING (true);

CREATE POLICY "Allow public insert chat messages" ON public.chat_messages
    FOR INSERT WITH CHECK (true);

CREATE POLICY "Allow public update chat messages" ON public.chat_messages
    FOR UPDATE USING (true);

-- Enable Realtime
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables 
        WHERE pubname = 'supabase_realtime' AND tablename = 'chat_messages'
    ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.chat_messages;
    END IF;
END $$;
